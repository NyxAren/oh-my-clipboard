import ClipCore
import Foundation
import Testing
@testable import ClipMac

@MainActor
private func makeModel(_ texts: [String], pageSize: Int = 100) async throws -> (ShelfModel, ClipStore) {
    let store = try ClipStore(path: ":memory:")
    for (offset, text) in texts.enumerated() {
        _ = try await store.upsert(makeClip(text, at: TimeInterval(1_000 + offset)))
    }
    return (ShelfModel(store: store, pageSize: pageSize, debounce: .zero), store)
}

struct ShelfModelTests {
    @Test func reloadShowsNewestFirstAndSelectsIt() async throws {
        let (model, _) = try await makeModel(["old", "new"])
        await model.reload()
        #expect(model.items.map(\.title) == ["new", "old"])
        #expect(model.selectedIndex == 0)
        #expect(model.totalCount == 2)
        #expect(model.focus == .cards)
    }

    @Test func searchSelectsFirstResult() async throws {
        let (model, _) = try await makeModel(["apple pie", "banana", "apple juice"])
        await model.reload()
        model.move(by: 2)
        await model.search("apple")
        #expect(model.items.map(\.title) == ["apple juice", "apple pie"])
        #expect(model.selectedIndex == 0)
    }

    @Test func staleResultsAreDropped() async throws {
        let (model, _) = try await makeModel(["apple", "banana"])
        await model.reload()
        model.updateQuery("apple")   // 排程中，還沒跑
        await model.search("banana") // 比較新的查詢先完成
        try await Task.sleep(for: .milliseconds(50))
        #expect(model.queryText == "banana")
        #expect(model.items.map(\.title) == ["banana"])
    }

    @Test func settleRunsAQueryThatIsStillWaitingForItsDebounce() async throws {
        // 打完字馬上按 Enter：要貼的是剛打的字的結果，不是上一次查詢的第一筆。
        let store = try ClipStore(path: ":memory:")
        for (offset, text) in ["apple", "banana"].enumerated() {
            _ = try await store.upsert(makeClip(text, at: TimeInterval(1_000 + offset)))
        }
        let model = ShelfModel(store: store, debounce: .seconds(10))
        await model.reload()
        model.updateQuery("apple")
        #expect(model.selectedItem?.title == "banana")
        await model.settle()
        #expect(model.items.map(\.title) == ["apple"])
        #expect(model.selectedItem?.title == "apple")
    }

    @Test func settleKeepsASettledSelection() async throws {
        let (model, _) = try await makeModel(["a1", "a2", "a3"])
        await model.reload()
        model.move(by: 2)
        await model.settle()
        #expect(model.selectedIndex == 2)
    }

    @Test func everyReloadIsANewPresentation() async throws {
        // 重開面板時選中的 id 可能沒變（剛貼的那筆被移到最前面），畫面仍要捲回選取處。
        let (model, _) = try await makeModel(["a"])
        await model.reload()
        let first = model.presentationID
        await model.reload()
        #expect(model.presentationID == first + 1)
    }

    @Test func emptyResultsHaveNoSelection() async throws {
        let (model, _) = try await makeModel(["apple"])
        await model.reload()
        await model.search("zzz")
        #expect(model.selectedIndex == nil)
        #expect(model.selectedItem == nil)
        model.move(by: 1)
        #expect(model.selectedIndex == nil)
    }

    @Test func moveClampsToTheEnds() async throws {
        let (model, _) = try await makeModel(["a1", "a2", "a3"])
        await model.reload()
        model.move(by: -1)
        #expect(model.selectedIndex == 0)
        model.move(by: 10)
        #expect(model.selectedIndex == 2)
        model.selectFirst()
        #expect(model.selectedIndex == 0)
        model.selectLast()
        #expect(model.selectedIndex == 2)
    }

    @Test func loadsTheNextPageNearTheEnd() async throws {
        let (model, _) = try await makeModel((1...30).map { "item \($0)" }, pageSize: 10)
        await model.reload()
        #expect(model.items.count == 10)
        model.move(by: 5)
        await model.loadNextPageIfNeeded()
        #expect(model.items.count == 20)
        #expect(Set(model.items.map(\.id)).count == 20)
    }

    @Test func loadMoreIgnoresWhereTheSelectionIs() async throws {
        // 用滑鼠捲到最後一張時，選取可能還在第一張，也要載下一頁。
        let (model, _) = try await makeModel((1...15).map { "item \($0)" }, pageSize: 10)
        await model.reload()
        await model.loadMore()
        #expect(model.items.count == 15)
        await model.loadMore()
        #expect(model.items.count == 15)
    }

    @Test func deleteKeepsSelectionInRange() async throws {
        let (model, store) = try await makeModel(["a", "b"])
        await model.reload()
        model.selectLast()
        await model.deleteSelected()
        #expect(model.items.map(\.title) == ["b"])
        #expect(model.selectedIndex == 0)
        #expect(model.totalCount == 1)
        #expect(try await store.count() == 1)
    }

    @Test func undoRestoresTheDeletedClipAndSelectsIt() async throws {
        let (model, store) = try await makeModel(["a", "b", "c"])
        await model.reload()
        model.select(index: 1)
        await model.deleteSelected()
        #expect(model.items.map(\.title) == ["c", "a"])

        await model.undoDelete()

        #expect(model.items.map(\.title) == ["c", "b", "a"])
        #expect(model.selectedItem?.title == "b")
        #expect(model.totalCount == 3)
        #expect(try await store.count() == 3)
    }

    @Test func undoGoesBackwardsThroughDeletes() async throws {
        let (model, _) = try await makeModel(["a", "b", "c"])
        await model.reload()
        await model.deleteSelected()  // c
        await model.deleteSelected()  // b
        await model.undoDelete()
        #expect(model.selectedItem?.title == "b")
        await model.undoDelete()
        #expect(model.selectedItem?.title == "c")
        await model.undoDelete()      // 沒有可以復原的了
        #expect(model.items.map(\.title) == ["c", "b", "a"])
    }

    @Test func reopeningThePanelForgetsUndo() async throws {
        let (model, store) = try await makeModel(["a", "b"])
        await model.reload()
        await model.deleteSelected()
        await model.reload()
        await model.undoDelete()
        #expect(try await store.count() == 1)
    }

    @Test func undoDropsTheOldestDeletesBeyondTheByteBudget() async throws {
        let store = try ClipStore(path: ":memory:")
        for (offset, text) in ["aaaaaaaa", "bbbbbbbb", "cccccccc"].enumerated() {
            _ = try await store.upsert(makeClip(text, at: TimeInterval(1_000 + offset)))
        }
        // 每筆 8 bytes，預算 10 bytes：只留得住最新的一筆刪除。
        let model = ShelfModel(store: store, debounce: .zero, undoByteBudget: 10)
        await model.reload()
        await model.deleteSelected()  // c
        await model.deleteSelected()  // b
        await model.undoDelete()
        await model.undoDelete()
        #expect(model.items.map(\.title) == ["bbbbbbbb", "aaaaaaaa"])
    }

    @Test func discardingUndoForgetsDeletes() async throws {
        let (model, store) = try await makeModel(["a", "b"])
        await model.reload()
        await model.deleteSelected()
        model.discardUndo()
        await model.undoDelete()
        #expect(try await store.count() == 1)
    }

    @Test func undoKeepsOnlyTheLast20Deletes() async throws {
        let (model, store) = try await makeModel((1...22).map { "item \($0)" })
        await model.reload()
        for _ in 1...21 { await model.deleteSelected() }
        for _ in 1...21 { await model.undoDelete() }
        #expect(try await store.count() == 21)
        #expect(ShelfModel.undoLimit == 20)
    }

    @Test func holdingDeleteDeletesSuccessiveClips() async throws {
        // 按住 ⌫ 時第二次刪除會在第一次完成前開始：兩次都要刪掉，而不是刪同一筆兩次。
        let (model, store) = try await makeModel(["a", "b", "c"])
        await model.reload()
        let first = Task { await model.deleteSelected() }
        let second = Task { await model.deleteSelected() }
        await first.value
        await second.value
        #expect(model.items.map(\.title) == ["a"])
        #expect(try await store.count() == 1)
    }

    @Test func undoSelectsAClipBeyondTheFirstPage() async throws {
        let (model, _) = try await makeModel((1...30).map { "item \($0)" }, pageSize: 10)
        await model.reload()
        await model.loadMore()
        await model.loadMore()
        model.select(index: 25)
        let deleted = model.selectedItem?.title
        await model.deleteSelected()
        await model.undoDelete()
        #expect(model.selectedItem?.title == deleted)
    }

    @Test func loadsFileURLsForFileCards() async throws {
        let store = try ClipStore(path: ":memory:")
        let reps = [Representation(pbIndex: 0, uti: "public.file-url", data: Data("file:///tmp/a.txt".utf8))]
        _ = try await store.upsert(makeClip("a.txt", kind: .file, representations: reps))
        let model = ShelfModel(store: store, debounce: .zero)
        await model.reload()
        let item = try #require(model.selectedItem)
        await model.loadExtrasIfNeeded(for: item)
        #expect(model.extras[item.id]?.fileURLs == [URL(fileURLWithPath: "/tmp/a.txt")])
    }
}
