import ClipCore
import Foundation
import Observation
import os

enum ShelfFocus: Equatable {
    case cards, search
}

/// 面板的狀態：目前的查詢、載入到哪一頁、選到哪一張。
@Observable
final class ShelfModel {
    /// 距離尾端剩這麼多筆時就先載下一頁，捲動時不會碰到底。
    static let prefetchDistance = 20
    /// ⌘Z 最多能復原幾次刪除。
    static let undoLimit = 20
    /// 復原堆疊最多佔多少記憶體：圖片是整張存著的，20 張截圖可能超過 1 GB。超過就丟掉最舊的。
    static let defaultUndoByteBudget = 200 * 1024 * 1024

    private(set) var items: [ClipItem] = []
    /// 結果是空的時候是 nil。
    private(set) var selectedIndex: Int?
    private(set) var totalCount = 0
    private(set) var queryText = ""
    private(set) var extras: [Int64: CardExtras] = [:]
    /// 每次叫出面板加一；畫面據此把卡片列捲回選取處（選中的 id 可能跟上次一樣）。
    private(set) var presentationID = 0
    var focus: ShelfFocus = .cards

    var selectedItem: ClipItem? { selectedIndex.map { items[$0] } }

    @ObservationIgnored private let store: ClipStore
    @ObservationIgnored private let pageSize: Int
    @ObservationIgnored private let debounce: Duration
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored private let undoByteBudget: Int
    @ObservationIgnored private let log = Logger(subsystem: "com.ohmyclipboard.OhMyClipboard", category: "shelf")
    /// 每次查詢加一；結果回來時編號不同，代表已經有更新的查詢，丟掉。
    @ObservationIgnored private var generation = 0
    @ObservationIgnored private var currentQuery = SearchQuery.parse("")
    /// 目前 items 是哪個查詢文字的結果；跟 queryText 不同代表還有查詢沒套用。
    @ObservationIgnored private var appliedQueryText: String?
    @ObservationIgnored private var hasMore = false
    @ObservationIgnored private var isLoadingPage = false
    @ObservationIgnored private var pendingSearch: Task<Void, Never>?
    @ObservationIgnored private var loadingExtras: Set<Int64> = []
    /// 這次叫出面板以來刪掉的項目，最新的在最後。
    @ObservationIgnored private var undoStack: [DeletedClip] = []
    /// 刪除與復原一個接一個做：按住 ⌫ 時，下一次刪除要等上一次刪完、選取移到下一張才開始。
    @ObservationIgnored private var editChain: Task<Void, Never>?

    init(
        store: ClipStore, pageSize: Int = 100, debounce: Duration = .milliseconds(60), now: @escaping () -> Date = { .now },
        undoByteBudget: Int = ShelfModel.defaultUndoByteBudget
    ) {
        self.store = store
        self.pageSize = pageSize
        self.debounce = debounce
        self.now = now
        self.undoByteBudget = undoByteBudget
    }

    /// 面板收起時呼叫：下次叫出面板本來就不能復原了，不必把刪掉的內容一直留在記憶體裡。
    func discardUndo() {
        undoStack = []
    }

    /// 每次叫出面板：清空查詢、載入第一頁、選第一筆、焦點回卡片列。
    func reload() async {
        focus = .cards
        extras = [:]
        undoStack = []
        await refreshTotalCount()
        await search("")
        presentationID += 1
    }

    /// 貼上、複製前呼叫：搜尋框的文字還沒查（debounce 中或查詢中）就先查完，
    /// 才不會貼成上一次查詢的第一筆。已經是最新結果時什麼都不做，選取不變。
    func settle() async {
        guard pendingSearch != nil || appliedQueryText != queryText else { return }
        await search(queryText)
    }

    /// 搜尋框每次變動都會呼叫；停一下（debounce）才真的查，打字時不會每個字都查一次。
    func updateQuery(_ text: String) {
        queryText = text
        pendingSearch?.cancel()
        pendingSearch = Task { [weak self, debounce] in
            do { try await Task.sleep(for: debounce) } catch { return }
            await self?.search(text)
        }
    }

    /// 立即搜尋；排程中、還沒跑的 `updateQuery` 會被取消。新結果一律選第一筆。
    func search(_ text: String) async {
        pendingSearch?.cancel()
        pendingSearch = nil
        queryText = text
        generation += 1
        let mine = generation
        let query = SearchQuery.parse(text, now: now())
        let page: [ClipItem]
        do {
            page = try await store.search(query, limit: pageSize)
        } catch {
            log.error("search failed: \(error, privacy: .public)")
            return
        }
        guard mine == generation else { return }
        currentQuery = query
        appliedQueryText = text
        items = page
        hasMore = page.count == pageSize
        selectedIndex = page.isEmpty ? nil : 0
    }

    func select(index: Int) {
        guard items.indices.contains(index) else { return }
        selectedIndex = index
    }

    /// 夾在範圍內；接近尾端時在背景載入下一頁。
    func move(by delta: Int) {
        guard let selectedIndex else { return }
        self.selectedIndex = min(max(selectedIndex + delta, 0), items.count - 1)
        if needsNextPage { Task { await loadNextPageIfNeeded() } }
    }

    func selectFirst() {
        if !items.isEmpty { selectedIndex = 0 }
    }

    func selectLast() {
        if !items.isEmpty { selectedIndex = items.count - 1 }
    }

    private var needsNextPage: Bool {
        guard hasMore, !isLoadingPage, let selectedIndex else { return false }
        return items.count - 1 - selectedIndex <= Self.prefetchDistance
    }

    /// 選取接近尾端時載下一頁。
    func loadNextPageIfNeeded() async {
        if needsNextPage { await loadMore() }
    }

    /// 還有下一頁就載入，不管選取在哪（最後一張卡片捲進畫面時用）。
    func loadMore() async {
        guard hasMore, !isLoadingPage, let last = items.last else { return }
        isLoadingPage = true
        defer { isLoadingPage = false }
        let mine = generation
        do {
            let page = try await store.search(currentQuery, after: SearchCursor(last), limit: pageSize)
            guard mine == generation else { return }
            items += page
            hasMore = page.count == pageSize
        } catch {
            log.error("loading next page failed: \(error, privacy: .public)")
        }
    }

    /// 刪除後選取留在同一個位置（刪的是最後一筆就退一格）。刪掉的內容留著給 ⌘Z 復原。
    func deleteSelected() async {
        await enqueueEdit { await $0.deleteSelectedNow() }
    }

    /// 放回最近一次刪除的那筆，重新查詢目前的搜尋並選到它（在後面的頁數也會載到它為止）。
    func undoDelete() async {
        await enqueueEdit { await $0.undoDeleteNow() }
    }

    private func enqueueEdit(_ edit: @escaping (ShelfModel) async -> Void) async {
        let previous = editChain
        let task = Task { [weak self] in
            await previous?.value
            guard let self else { return }
            await edit(self)
        }
        editChain = task
        await task.value
    }

    private func deleteSelectedNow() async {
        guard let index = selectedIndex else { return }
        let id = items[index].id
        do {
            guard let removed = try await store.takeOut(id: id) else { return }
            undoStack.append(removed)
            if undoStack.count > Self.undoLimit { undoStack.removeFirst() }
            // 最新的一筆一定留著，就算它自己就超過預算。
            var bytes = undoStack.reduce(0) { $0 + $1.byteSize }
            while bytes > undoByteBudget, undoStack.count > 1 {
                bytes -= undoStack.removeFirst().byteSize
            }
            log.notice("deleted clip \(id)")
        } catch {
            log.error("delete failed: \(error, privacy: .public)")
            return
        }
        // 刪除期間清單可能已經換成別的查詢結果；照 id 找，不要刪錯位置。
        guard let current = items.firstIndex(where: { $0.id == id }) else { return }
        items.remove(at: current)
        extras[id] = nil
        selectedIndex = items.isEmpty ? nil : min(current, items.count - 1)
        await refreshTotalCount()
    }

    private func undoDeleteNow() async {
        guard let clip = undoStack.popLast() else { return }
        let id: Int64
        do {
            id = try await store.restore(clip)
            log.notice("restored clip \(clip.item.id) as \(id)")
        } catch {
            log.error("undo failed: \(error, privacy: .public)")
            undoStack.append(clip)
            return
        }
        await refreshTotalCount()
        await search(queryText)
        var found = items.firstIndex { $0.id == id }
        while found == nil, hasMore {
            let before = items.count
            await loadMore()
            guard items.count > before else { break }
            found = items.firstIndex { $0.id == id }
        }
        if let found { selectedIndex = found }
    }

    /// 卡片出現時才讀：rich 讀 RTF 做預覽，file 讀路徑。
    func loadExtrasIfNeeded(for item: ClipItem) async {
        guard item.kind == .rich || item.kind == .file,
              extras[item.id] == nil, !loadingExtras.contains(item.id)
        else { return }
        loadingExtras.insert(item.id)
        defer { loadingExtras.remove(item.id) }
        do {
            var loaded = CardExtras()
            if item.kind == .rich {
                let rtf = try await store.representations(of: item.id, uti: "public.rtf").first
                loaded.richText = rtf.flatMap { CardContentFactory.richPreview(fromRTF: $0.data) }
            } else {
                loaded.fileURLs = try await store.representations(of: item.id, uti: ClipBuilder.fileURL)
                    .compactMap { URL(dataRepresentation: $0.data, relativeTo: nil) }
                    .filter(\.isFileURL)
            }
            extras[item.id] = loaded
        } catch {
            log.error("loading card extras failed: \(error, privacy: .public)")
        }
    }

    private func refreshTotalCount() async {
        do {
            totalCount = try await store.count()
        } catch {
            log.error("count failed: \(error, privacy: .public)")
        }
    }
}
