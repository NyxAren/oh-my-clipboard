import Foundation
import Testing
@testable import ClipCore

/// 依序寫入，時間 1000、1001…，所以後寫入的排前面。
private func storeWith(_ clips: [NewClip]) async throws -> ClipStore {
    let store = try makeStore()
    try await store.upsertAll(clips)
    return store
}

private func storeWithTexts(_ texts: [String]) async throws -> ClipStore {
    try await storeWith(texts.enumerated().map { makeClip($1, at: 1_000 + Double($0)) })
}

private func titles(_ store: ClipStore, _ input: String) async throws -> [String] {
    try await store.search(SearchQuery.parse(input)).map(\.title)
}

struct ClipStoreSearchTests {
    @Test func emptyQueryListsNewestFirst() async throws {
        let store = try await storeWithTexts(["one", "two", "three"])
        #expect(try await titles(store, "") == ["three", "two", "one"])
    }

    @Test func sameTimestampBreaksTieByNewestID() async throws {
        let store = try await storeWith([makeClip("a", at: 5), makeClip("b", at: 5), makeClip("c", at: 5)])
        #expect(try await titles(store, "") == ["c", "b", "a"])
    }

    @Test(arguments: ["簿", "剪貼", "剪貼簿", "貼簿管理"])
    func findsChineseTermsOfAnyLength(term: String) async throws {
        let store = try await storeWithTexts(["剪貼簿管理工具", "天氣很好", "hello"])
        #expect(try await titles(store, term) == ["剪貼簿管理工具"])
    }

    @Test(arguments: ["h", "he", "hel", "ELLO", "wörld"])
    func findsLatinTermsIgnoringCaseAndDiacritics(term: String) async throws {
        let store = try await storeWithTexts(["Hello World", "天氣很好"])
        #expect(try await titles(store, term) == ["Hello World"])
    }

    @Test func termsAreAndedAndOrderInsensitive() async throws {
        let store = try await storeWithTexts(["foo then bar", "only foo", "only bar"])
        #expect(try await titles(store, "bar foo") == ["foo then bar"])
        #expect(try await titles(store, "ba fo") == ["foo then bar"])
        #expect(try await titles(store, "bar 剪貼簿").isEmpty)
    }

    @Test func mixesLongAndShortTerms() async throws {
        let store = try await storeWithTexts(["會議記錄 Q3 budget", "會議 Q4", "budget only"])
        #expect(try await titles(store, "q3 budget 會議") == ["會議記錄 Q3 budget"])
    }

    @Test(arguments: [
        ("%", "100% sure"),
        ("_", "snake_case"),
        ("\\", "C:\\Users"),
        ("\"", "say \"hi\""),
        ("\"hi\"", "say \"hi\""),
        ("0%", "100% sure"),
        ("e_c", "snake_case"),
        (":\\u", "C:\\Users"),
    ])
    func specialCharactersMatchLiterally(term: String, expected: String) async throws {
        let store = try await storeWithTexts(["100% sure", "snake_case", "C:\\Users", "say \"hi\"", "plain words"])
        #expect(try await titles(store, term) == [expected])
    }

    @Test func ftsOperatorsAreNotInterpreted() async throws {
        let store = try await storeWithTexts(["alpha beta", "gamma"])
        #expect(try await titles(store, "alpha OR gamma").isEmpty)
        #expect(try await titles(store, "NOT").isEmpty)
        #expect(try await titles(store, "gam*").isEmpty)
        #expect(try await titles(store, "(alpha)").isEmpty)
    }

    @Test func appFilterMatchesBundleIDOrNamePrefixIgnoringCase() async throws {
        let store = try await storeWith([
            makeClip("from safari", at: 1, bundleID: "com.apple.Safari", appName: "Safari"),
            makeClip("from notes", at: 2, bundleID: "com.apple.Notes", appName: "Notes"),
            makeClip("from slack", at: 3, bundleID: "com.tinyspeck.slackmacgap", appName: "Slack"),
            makeClip("unknown", at: 4, bundleID: nil, appName: nil),
        ])
        #expect(try await titles(store, "app:SAF") == ["from safari"])
        #expect(try await titles(store, "app:com.apple") == ["from notes", "from safari"])
        #expect(try await titles(store, "app:apple").isEmpty)
        #expect(try await titles(store, "app:notes app:slack") == ["from slack", "from notes"])
        #expect(try await titles(store, "app:sa from") == ["from safari"])
    }

    @Test func appFilterEscapesWildcards() async throws {
        let store = try await storeWith([
            makeClip("ab", at: 1, bundleID: "ab.app", appName: "AB"),
            makeClip("a_", at: 2, bundleID: "a_.app", appName: "A_"),
        ])
        #expect(try await titles(store, "app:a_") == ["a_"])
        #expect(try await titles(store, "app:%").isEmpty)
    }

    @Test func typeFilterSelectsKinds() async throws {
        let store = try await storeWith([
            makeClip("text", kind: .text, at: 1),
            makeClip("link", kind: .link, at: 2),
            makeClip("image", kind: .image, at: 3),
        ])
        #expect(try await titles(store, "type:link") == ["link"])
        #expect(try await titles(store, "type:image type:text") == ["image", "text"])
    }

    @Test func dateFilterIsHalfOpen() async throws {
        let store = try await storeWith([
            makeClip("before", at: 99.999),
            makeClip("start", at: 100),
            makeClip("inside", at: 150),
            makeClip("end", at: 200),
        ])
        var query = SearchQuery()
        query.dateRange = Date(timeIntervalSince1970: 100)..<Date(timeIntervalSince1970: 200)
        #expect(try await store.search(query).map(\.title) == ["inside", "start"])
    }

    @Test func paginatesWithKeysetCursorAcrossEqualTimestamps() async throws {
        let store = try await storeWith([
            makeClip("a", at: 1), makeClip("b", at: 2), makeClip("c", at: 2),
            makeClip("d", at: 2), makeClip("e", at: 3),
        ])
        var seen: [String] = []
        var cursor: SearchCursor?
        repeat {
            let page = try await store.search(SearchQuery(), after: cursor, limit: 2)
            seen += page.map(\.title)
            cursor = page.count == 2 ? page.last.map(SearchCursor.init) : nil
        } while cursor != nil
        #expect(seen == ["e", "d", "c", "b", "a"])
    }

    @Test func paginationKeepsFilters() async throws {
        let store = try await storeWith((0..<7).map { makeClip("match \($0)", at: Double($0)) }
            + (0..<7).map { makeClip("other \($0)", at: Double($0) + 0.5) })
        let first = try await store.search(SearchQuery.parse("match"), limit: 3)
        let second = try await store.search(SearchQuery.parse("match"), after: first.last.map(SearchCursor.init), limit: 3)
        #expect(first.map(\.title) == ["match 6", "match 5", "match 4"])
        #expect(second.map(\.title) == ["match 3", "match 2", "match 1"])
    }

    @Test func decomposedQueryMatchesComposedText() async throws {
        let store = try await storeWithTexts(["café au lait", "cafe"])
        #expect(try await titles(store, "caf\u{0065}\u{0301} au") == ["café au lait"])
        #expect(try await titles(store, "e\u{0301}") == ["cafe", "café au lait"])
    }

    @Test func bumpedItemMovesToTop() async throws {
        let store = try await storeWithTexts(["old", "new"])
        let old = try #require(try await store.search(SearchQuery.parse("old")).first)
        try await store.bump(id: old.id, at: Date(timeIntervalSince1970: 5_000))
        #expect(try await titles(store, "") == ["old", "new"])
    }

    @Test func searchesSearchTextNotTitle() async throws {
        let clip = NewClip(
            kind: .image, checksum: Data([1]), title: "1024×768 圖片", searchText: "screenshot",
            sourceBundleID: nil, sourceAppName: nil, copiedAt: Date(timeIntervalSince1970: 1),
            representations: [Representation(pbIndex: 0, uti: "public.png", data: Data([0]))], thumbnail: nil
        )
        let store = try await storeWith([clip])
        #expect(try await titles(store, "screen") == ["1024×768 圖片"])
        #expect(try await titles(store, "圖片").isEmpty)
    }
}
