import ClipCore
import Foundation

/// `OhMyClipboard --dump [--query 文字] [--limit N] [--db 路徑]`：印出最近的項目（debug 用）。
enum DumpCommand {
    static func run(databaseURL: URL, query: String, limit: Int) async -> Int32 {
        guard FileManager.default.fileExists(atPath: databaseURL.path) else {
            FileHandle.standardError.write(Data("Database not found: \(databaseURL.path)\n".utf8))
            return 66  // EX_NOINPUT
        }
        do {
            let store = try ClipStore(readOnlyPath: databaseURL.path)
            let items = try await store.search(SearchQuery.parse(query), limit: limit)
            let total = try await store.count()
            print(ClipDump.format(items, total: total), terminator: "")
            return 0
        } catch {
            FileHandle.standardError.write(Data("Cannot read the database: \(error)\n".utf8))
            return 1
        }
    }
}
