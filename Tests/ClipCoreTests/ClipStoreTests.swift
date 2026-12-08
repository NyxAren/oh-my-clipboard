import Foundation
import Testing
@testable import ClipCore

struct ClipStoreTests {
    @Test func insertsNewClipAndReadsItBack() async throws {
        let store = try makeStore()
        let reps = [
            Representation(pbIndex: 0, uti: "public.utf8-plain-text", data: Data("hi".utf8)),
            Representation(pbIndex: 0, uti: "public.html", data: Data("<b>hi</b>".utf8)),
        ]
        let result = try await store.upsert(makeClip("hi", kind: .rich, at: 500, representations: reps))

        guard case .inserted(let id) = result else {
            Issue.record("expected insert, got \(result)")
            return
        }
        let item = try #require(try await store.item(id: id))
        #expect(item.kind == .rich)
        #expect(item.title == "hi")
        #expect(item.sourceBundleID == "com.apple.Safari")
        #expect(item.sourceAppName == "Safari")
        #expect(item.createdAt == Date(timeIntervalSince1970: 500))
        #expect(item.lastCopiedAt == Date(timeIntervalSince1970: 500))
        #expect(item.copyCount == 1)
        #expect(item.byteSize == 2 + 9)
        #expect(try await store.representations(of: id) == reps)
    }

    @Test func sameChecksumBumpsInsteadOfDuplicating() async throws {
        let store = try makeStore()
        let first = try await store.upsert(makeClip("hello", at: 100, bundleID: "a", appName: "A"))
        let second = try await store.upsert(makeClip("hello", at: 200, bundleID: "b", appName: "B"))

        guard case .inserted(let id) = first else {
            Issue.record("expected insert, got \(first)")
            return
        }
        #expect(second == .bumped(id))
        #expect(try await store.count() == 1)
        let item = try #require(try await store.item(id: id))
        #expect(item.createdAt == Date(timeIntervalSince1970: 100))
        #expect(item.lastCopiedAt == Date(timeIntervalSince1970: 200))
        #expect(item.copyCount == 2)
        #expect(item.sourceBundleID == "b")
        #expect(item.sourceAppName == "B")
    }

    @Test func rejectsClipWithoutRepresentations() async throws {
        let store = try makeStore()
        await #expect(throws: ClipStoreError.noRepresentations) {
            try await store.upsert(makeClip("x", representations: []))
        }
        #expect(try await store.count() == 0)
    }

    @Test func storesFoldedAndTruncatedSearchText() async throws {
        let store = try makeStore()
        let long = "Café " + String(repeating: "a", count: 200_000)
        let result = try await store.upsert(makeClip(long))
        guard case .inserted(let id) = result else {
            Issue.record("expected insert, got \(result)")
            return
        }
        let stored = try #require(try await store.searchText(of: id))
        #expect(stored.hasPrefix("cafe aaa"))
        #expect(stored.count == 100_000)
    }

    @Test func bumpMovesItemToNewTimeAndCountsIt() async throws {
        let store = try makeStore()
        guard case .inserted(let id) = try await store.upsert(makeClip("x", at: 100)) else {
            Issue.record("expected insert")
            return
        }
        try await store.bump(id: id, at: Date(timeIntervalSince1970: 900))

        let item = try #require(try await store.item(id: id))
        #expect(item.lastCopiedAt == Date(timeIntervalSince1970: 900))
        #expect(item.copyCount == 2)
    }

    @Test func deleteRemovesItemAndItsRepresentations() async throws {
        let store = try makeStore()
        guard case .inserted(let id) = try await store.upsert(makeClip("x")) else {
            Issue.record("expected insert")
            return
        }
        try await store.delete(id: id)

        #expect(try await store.item(id: id) == nil)
        #expect(try await store.representations(of: id).isEmpty)
        #expect(try await store.count() == 0)
    }

    @Test func upsertAllIsAtomic() async throws {
        let store = try makeStore()
        let clips = [makeClip("a"), makeClip("b", representations: [])]

        await #expect(throws: ClipStoreError.noRepresentations) {
            try await store.upsertAll(clips)
        }
        #expect(try await store.count() == 0)

        let results = try await store.upsertAll([makeClip("a"), makeClip("b"), makeClip("a")])
        #expect(results.count == 3)
        #expect(results[2] == .bumped(results[0].id))
        #expect(try await store.count() == 2)
    }
}
