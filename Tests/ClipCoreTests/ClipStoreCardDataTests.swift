import Foundation
import Testing
@testable import ClipCore

struct ClipStoreCardDataTests {
    @Test func itemsCarryTheirTextLength() async throws {
        let store = try makeStore()
        _ = try await store.upsert(makeClip("你好 world"))
        let item = try #require(try await store.search(SearchQuery()).first)
        #expect(item.textLength == 8)
    }

    @Test func readsOnlyTheRequestedType() async throws {
        let store = try makeStore()
        let reps = [
            Representation(pbIndex: 0, uti: "public.file-url", data: Data("file:///a.txt".utf8)),
            Representation(pbIndex: 0, uti: "public.utf8-plain-text", data: Data("a.txt".utf8)),
            Representation(pbIndex: 1, uti: "public.file-url", data: Data("file:///b.txt".utf8)),
        ]
        let id = try await store.upsert(makeClip("a.txt", kind: .file, representations: reps)).id
        let urls = try await store.representations(of: id, uti: "public.file-url")
        #expect(urls.map(\.data) == [Data("file:///a.txt".utf8), Data("file:///b.txt".utf8)])
        #expect(try await store.representations(of: id, uti: "public.rtf").isEmpty)
    }
}
