import ClipCore
import SwiftUI

/// 面板的外框：玻璃底、搜尋列、項目數。搜尋框和卡片列由呼叫端放進來：
/// 截圖時搜尋框用 `SearchPlaceholder`、卡片列不包 ScrollView（ImageRenderer 畫不出 NSScrollView，整張會變空白）。
struct ShelfChrome<Search: View, Row: View>: View {
    let totalCount: Int
    /// 有值時齒輪是選單（設定、結束）；截圖時是 nil，畫靜態圖示（ImageRenderer 畫不出 Menu）。
    var onOpenSettings: (() -> Void)? = nil
    @ViewBuilder let search: Search
    @ViewBuilder let row: Row

    var body: some View {
        VStack(spacing: ShelfMetrics.topBarSpacing) {
            topBar
            row
        }
        .padding(.vertical, ShelfMetrics.chromePadding)
        .frame(height: ShelfMetrics.panelHeight)
        // 玻璃放在背景層：直接套在內容上時，ImageRenderer 截圖會把玻璃上的文字吃掉。
        .background { Color.clear.glassEffect(.regular, in: .rect(cornerRadius: ShelfMetrics.panelCornerRadius)) }
    }

    private var topBar: some View {
        ZStack {
            search
            HStack {
                Spacer()
                Text(localized("\(totalCount) items"))
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                gear
            }
            .padding(.horizontal, 20)
        }
        .frame(height: ShelfMetrics.topBarHeight)
    }

    private var gearIcon: some View {
        Image(systemName: "gearshape")
            .font(.system(size: 14))
            .foregroundStyle(.secondary)
            .frame(width: 28, height: 28)
            .contentShape(.rect)
    }

    @ViewBuilder private var gear: some View {
        if let onOpenSettings {
            Menu {
                Button(localized("Settings…"), action: onOpenSettings)
                Divider()
                Button(localized("Quit oh-my-clipboard")) { NSApp.terminate(nil) }
            } label: {
                gearIcon
            }
            .menuStyle(.button)
            .buttonStyle(.plain)
            .menuIndicator(.hidden)
            .fixedSize()
            .help(localized("Settings"))
        } else {
            gearIcon
        }
    }
}

/// 卡片列。單擊選取、雙擊貼上；卡片出現時通知呼叫端（載入額外資料、下一頁）。
/// 左右的留白由呼叫端加：捲動區用 contentMargins，捲到選中的卡片時才會留白。
struct CardRow: View {
    let cards: [CardContent]
    let selectedID: Int64?
    var now: Date = .now
    var onSelect: (Int64) -> Void = { _ in }
    var onActivate: (Int64) -> Void = { _ in }
    var onAppear: (Int64) -> Void = { _ in }

    var body: some View {
        LazyHStack(spacing: ShelfMetrics.cardSpacing) {
            ForEach(cards) { card in
                CardView(content: card, isSelected: card.id == selectedID, now: now)
                    .id(card.id)
                    .contentShape(.rect)
                    // 單擊和雙擊同時辨識：單擊不必等雙擊逾時就選取，雙擊的第一下也只是先選取。
                    .onTapGesture(count: 2) { onActivate(card.id) }
                    .simultaneousGesture(TapGesture().onEnded { onSelect(card.id) })
                    .onAppear { onAppear(card.id) }
            }
        }
        .padding(.vertical, ShelfMetrics.rowVerticalInset)
    }
}

/// 搜尋框的外框。裡面的輸入元件由呼叫端放：實際畫面是沒有邊框的 NSSearchField，
/// 截圖是 `SearchPlaceholder`；外框由 SwiftUI 畫，兩邊才會一致。
struct SearchCapsule<Field: View>: View {
    @ViewBuilder let field: Field

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.secondary)
            field
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .frame(width: 440, height: 34)
        .background(.fill.tertiary, in: .capsule)
    }
}

/// 截圖用的搜尋框內容：沒輸入時顯示提示文字。
struct SearchPlaceholder: View {
    static let prompt = localized("Search, or filter with type:link, app:Safari, date:today")
    var query: String = ""

    var body: some View {
        Text(query.isEmpty ? Self.prompt : query)
            .font(.system(size: 13))
            .foregroundStyle(query.isEmpty ? .tertiary : .primary)
            .lineLimit(1)
    }
}

/// 實際顯示的面板內容：搜尋框是真的 NSSearchField，卡片列可以捲動，選取改變時捲到那張卡片。
struct ShelfRootView: View {
    let model: ShelfModel
    let cards: CardCache
    let searchField: ShelfSearchField
    /// 單擊卡片：選取並把焦點拉回卡片列。
    var onSelect: (Int) -> Void
    /// 雙擊卡片：貼上那一張。
    var onActivate: (Int) -> Void
    /// 選取改變（鍵盤、滑鼠、搜尋結果更新都算）。
    var onSelectionChange: () -> Void = {}
    /// 齒輪選單的「設定…」。
    var onOpenSettings: () -> Void = {}

    var body: some View {
        ShelfChrome(totalCount: model.totalCount, onOpenSettings: onOpenSettings) {
            SearchCapsule { SearchFieldHost(field: searchField) }
        } row: {
            ScrollViewReader { proxy in
                ScrollView(.horizontal) {
                    CardRow(
                        cards: model.items.map { cards.card(for: $0, extras: model.extras[$0.id]) },
                        selectedID: model.selectedItem?.id,
                        onSelect: { id in index(of: id).map(onSelect) },
                        onActivate: { id in index(of: id).map(onActivate) },
                        onAppear: cardAppeared
                    )
                }
                // .hidden 在「顯示捲軸：永遠」時還是會在底部留 17 pt 給捲軸，卡片會被切掉。
                .scrollIndicators(.never)
                .contentMargins(.horizontal, ShelfMetrics.rowInset, for: .scrollContent)
                // 重開面板時選中的 id 可能沒變（剛貼的那筆移到最前面），也要捲回選取處。
                .onChange(of: model.presentationID) {
                    if let id = model.selectedItem?.id { proxy.scrollTo(id, anchor: .leading) }
                }
                .onChange(of: model.selectedItem?.id) { _, id in
                    onSelectionChange()
                    guard let id else { return }
                    withAnimation(.easeOut(duration: 0.15)) { proxy.scrollTo(id) }
                }
            }
        }
    }

    private func index(of id: Int64) -> Int? {
        model.items.firstIndex { $0.id == id }
    }

    private func cardAppeared(_ id: Int64) {
        guard let item = model.items.first(where: { $0.id == id }) else { return }
        Task { await model.loadExtrasIfNeeded(for: item) }
        if id == model.items.last?.id { Task { await model.loadMore() } }
    }
}

/// 卡片內容的快取：縮圖解碼和圖示取色都不便宜，選取一變整列就會重畫，不能每次重算。
/// 項目被再次複製（lastCopiedAt 變了）或額外資料載入後才重建。
final class CardCache {
    private let appearance: AppAppearance
    private var entries: [Int64: (item: ClipItem, extras: CardExtras?, card: CardContent)] = [:]

    init(appearance: AppAppearance) {
        self.appearance = appearance
    }

    func card(for item: ClipItem, extras: CardExtras?) -> CardContent {
        if let entry = entries[item.id], entry.item == item, entry.extras == extras { return entry.card }
        let card = CardContentFactory.make(item, extras: extras, appearance: appearance)
        entries[item.id] = (item, extras, card)
        return card
    }

    func removeAll() {
        entries.removeAll()
    }
}
