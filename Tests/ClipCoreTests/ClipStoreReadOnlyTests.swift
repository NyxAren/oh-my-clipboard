import Foundation
import Testing
@testable import ClipCore

/// `--dump` 用的唯讀開檔：絕不修改、改名或建立任何檔案（review：原本會把非 DB 檔當損毀移走）。
struct ClipStoreReadOnlyTests {
    private func siblings(of url: URL) throws -> [String] {
        try FileManager.default.contentsOfDirectory(atPath: url.deletingLastPathComponent().path).sorted()
    }

    @Test func readsAnExistingDatabase() async throws {
        try await withTemporaryDirectory { directory in
            let path = directory.appending(path: "clips.sqlite").path
            let writer = try ClipStore(path: path)
            try await writer.upsert(makeClip("hello read only"))

            let reader = try ClipStore(readOnlyPath: path)
            #expect(try await reader.search(SearchQuery.parse("read")).map(\.title) == ["hello read only"])
            #expect(try await reader.count() == 1)
        }
    }

    @Test func refusesToWrite() async throws {
        try await withTemporaryDirectory { directory in
            let path = directory.appending(path: "clips.sqlite").path
            _ = try ClipStore(path: path)
            let reader = try ClipStore(readOnlyPath: path)
            await #expect(throws: SQLiteError.self) { try await reader.upsert(makeClip("x")) }
        }
    }

    @Test func leavesNonDatabaseFilesUntouched() async throws {
        try await withTemporaryDirectory { directory in
            let url = directory.appending(path: "notes.txt")
            try Data("not a database".utf8).write(to: url)

            #expect(throws: (any Error).self) { try ClipStore(readOnlyPath: url.path) }
            let contents = try Data(contentsOf: url)
            let names = try siblings(of: url)
            #expect(contents == Data("not a database".utf8))
            #expect(names == ["notes.txt"])
        }
    }

    @Test func missingFileIsNotCreated() async throws {
        try await withTemporaryDirectory { directory in
            let url = directory.appending(path: "missing.sqlite")
            #expect(throws: SQLiteError.self) { try ClipStore(readOnlyPath: url.path) }
            let names = try siblings(of: url)
            #expect(names.isEmpty)
        }
    }

    @Test func refusesSchemasItCannotRead() async throws {
        try await withTemporaryDirectory { directory in
            let path = directory.appending(path: "clips.sqlite").path
            let db = try SQLiteConnection(path: path)
            try db.execute("PRAGMA user_version = \(Schema.migrations.count + 1)")
            db.close()
            #expect(throws: SchemaError.newerThanSupported(found: Schema.migrations.count + 1, supported: Schema.migrations.count)) {
                try ClipStore(readOnlyPath: path)
            }

            let empty = directory.appending(path: "empty.sqlite").path
            try SQLiteConnection(path: empty).execute("CREATE TABLE t(x)")
            #expect(throws: SchemaError.notMigrated(found: 0, expected: Schema.migrations.count)) {
                try ClipStore(readOnlyPath: empty)
            }
        }
    }
}
