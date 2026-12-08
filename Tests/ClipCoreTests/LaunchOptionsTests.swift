import Foundation
import Testing
@testable import ClipCore

struct LaunchOptionsTests {
    @Test func noArgumentsRunsTheApp() throws {
        let options = try LaunchOptions.parse([])
        #expect(options == LaunchOptions(mode: .app, databasePath: nil, pasteboardName: nil))
    }

    @Test func dumpDefaults() throws {
        #expect(try LaunchOptions.parse(["--dump"]).mode == .dump(query: "", limit: 50))
    }

    @Test func dumpWithQueryAndLimit() throws {
        let options = try LaunchOptions.parse(["--dump", "--query", "type:link 中文", "--limit", "5", "--db", "/tmp/x.sqlite"])
        #expect(options.mode == .dump(query: "type:link 中文", limit: 5))
        #expect(options.databasePath == "/tmp/x.sqlite")
    }

    @Test func watchNamedPasteboard() throws {
        let options = try LaunchOptions.parse(["--watch-pasteboard", "e2e-123", "--db", "/tmp/e2e.sqlite"])
        #expect(options.mode == .app)
        #expect(options.pasteboardName == "e2e-123")
    }

    @Test func ignoresArgumentsAddedBySystem() throws {
        // Finder／open 舊版會帶 -psn_…；`-Key value` 是 NSUserDefaults 的參數網域。
        let options = try LaunchOptions.parse(["-psn_0_12345", "-NSDocumentRevisionsDebugMode", "YES", "--dump"])
        #expect(options.mode == .dump(query: "", limit: 50))
    }

    @Test func rejectsBadInput() {
        #expect(throws: LaunchOptionsError.missingValue("--db")) { try LaunchOptions.parse(["--db"]) }
        #expect(throws: LaunchOptionsError.missingValue("--query")) { try LaunchOptions.parse(["--dump", "--query"]) }
        #expect(throws: LaunchOptionsError.invalidLimit("0")) { try LaunchOptions.parse(["--dump", "--limit", "0"]) }
        #expect(throws: LaunchOptionsError.invalidLimit("abc")) { try LaunchOptions.parse(["--dump", "--limit", "abc"]) }
        #expect(throws: LaunchOptionsError.unknownOption("--frobnicate")) { try LaunchOptions.parse(["--frobnicate"]) }
        #expect(throws: LaunchOptionsError.dumpOnly("--limit")) { try LaunchOptions.parse(["--limit", "3"]) }
        #expect(throws: LaunchOptionsError.watchRequiresDatabase) { try LaunchOptions.parse(["--watch-pasteboard", "e2e"]) }
    }

    @Test func defaultDatabaseLivesInApplicationSupport() {
        let support = URL(fileURLWithPath: "/Users/someone/Library/Application Support")
        #expect(LaunchOptions.defaultDatabaseURL(applicationSupport: support).path
            == "/Users/someone/Library/Application Support/OhMyClipboard/clips.sqlite")
    }
}
