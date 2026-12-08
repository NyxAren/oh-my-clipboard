import Foundation
import Testing
@testable import ClipCore

/// 面板的 ⌘Z：刪除時把整筆拿出來，復原時放回去。
struct ClipStoreUndoTests {
    private let reps = [
        Representation(pbIndex: 0, uti: "public.rtf", data: Data("{\\rtf1 hi}".utf8)),
        Representation(pbIndex: 0, uti: "public.utf8-plain-text", data: Data("hi".utf8)),
        Representation(pbIndex: 1, uti: "public.png", data: Data("png".utf8)),
    ]

    @Test func takeOutReturnsEverythingAndDeletes() async throws {
        let store = try makeStore()
        let id = try await store.upsert(makeClip("hi there", kind: .rich, at: 100, representations: reps)).id
        try await store.bump(id: id, at: Date(timeIntervalSince1970: 200))

        let taken = try #require(try await store.takeOut(id: id))

        #expect(taken.item.title == "hi there")
        #expect(taken.item.copyCount == 2)
        #expect(taken.representations == reps)
        #expect(try await store.count() == 0)
        #expect(try await store.scalar("SELECT count(*) FROM representations") == 0)
        #expect(try await store.takeOut(id: id) == nil)
    }

    @Test func restorePutsBackTheSameClip() async throws {
        let store = try makeStore()
        let original = try await store.upsert(makeClip("needle words", kind: .rich, at: 100, representations: reps)).id
        try await store.bump(id: original, at: Date(timeIntervalSince1970: 200))
        let before = try #require(try await store.item(id: original))
        let taken = try #require(try await store.takeOut(id: original))

        let id = try await store.restore(taken)

        let after = try #require(try await store.item(id: id))
        #expect(after.kind == before.kind && after.title == before.title)
        #expect(after.createdAt == before.createdAt && after.lastCopiedAt == before.lastCopiedAt)
        #expect(after.copyCount == 2 && after.byteSize == before.byteSize && after.textLength == before.textLength)
        #expect(after.sourceBundleID == before.sourceBundleID && after.sourceAppName == before.sourceAppName)
        #expect(try await store.representations(of: id) == reps)
        #expect(try await store.search(SearchQuery.parse("needle")).map(\.id) == [id])
    }

    @Test func restoreReturnsTheExistingItemWhenTheContentCameBack() async throws {
        let store = try makeStore()
        let taken = try #require(try await store.takeOut(id: try await store.upsert(makeClip("again", at: 100)).id))
        let recopied = try await store.upsert(makeClip("again", at: 300)).id

        #expect(try await store.restore(taken) == recopied)
        #expect(try await store.count() == 1)
    }

    @Test func restoreAfterTheIDWasReused() async throws {
        // 沒有 AUTOINCREMENT：刪掉最大的 id 之後，下一筆新的會拿到同一個 id。
        let store = try makeStore()
        let id = try await store.upsert(makeClip("first", at: 100)).id
        let taken = try #require(try await store.takeOut(id: id))
        let reused = try await store.upsert(makeClip("second", at: 200)).id
        #expect(reused == id)

        let restored = try await store.restore(taken)

        #expect(restored != reused)
        #expect(try await store.item(id: restored)?.title == "first")
        #expect(try await store.item(id: reused)?.title == "second")
    }

    @Test func restorePreservesTheThumbnail() async throws {
        let store = try makeStore()
        let clip = NewClip(kind: .image, checksum: Data("img".utf8), title: "2×2 圖片", searchText: "",
                           sourceBundleID: nil, sourceAppName: nil, copiedAt: Date(timeIntervalSince1970: 1),
                           representations: [Representation(pbIndex: 0, uti: "public.png", data: Data("p".utf8))],
                           thumbnail: Data("thumb".utf8))
        let taken = try #require(try await store.takeOut(id: try await store.upsert(clip).id))
        let id = try await store.restore(taken)
        #expect(try await store.item(id: id)?.thumbnail == Data("thumb".utf8))
    }
}
