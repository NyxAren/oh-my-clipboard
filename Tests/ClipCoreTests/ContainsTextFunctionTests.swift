import Foundation
import Testing
@testable import ClipCore

struct ContainsTextFunctionTests {
    private func contains(_ haystack: SQLValue, _ needle: SQLValue) throws -> Int64? {
        let db = try SQLiteConnection(path: ":memory:")
        try db.registerContainsText()
        return try db.query("SELECT contains_text(?, ?)", [haystack, needle])[0].int(0)
    }

    @Test(arguments: [
        ("hello world", "lo w", 1),
        ("hello world", "low", 0),
        ("剪貼簿管理", "簿", 1),
        ("剪貼簿管理", "貼簿管", 1),
        ("剪貼簿管理", "簿理", 0),
        ("100% sure", "%", 1),
        ("snake_case", "_", 1),
        ("C:\\Users", "\\", 1),
        ("abc", "", 1),
        ("", "a", 0),
        ("Hello", "hello", 0),
    ])
    func matchesExactSubstring(haystack: String, needle: String, expected: Int64) throws {
        #expect(try contains(.text(haystack), .text(needle)) == expected)
    }

    @Test func nullArgumentGivesNull() throws {
        #expect(try contains(.null, .text("a")) == nil)
        #expect(try contains(.text("a"), .null) == nil)
    }

    @Test func textAfterEmbeddedNulIsSearched() throws {
        #expect(try contains(.text("a\0bc"), .text("bc")) == 1)
    }
}
