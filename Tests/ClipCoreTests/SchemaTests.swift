import Foundation
import Testing
@testable import ClipCore

private func userVersion(_ db: SQLiteConnection) throws -> Int64? {
    try db.query("PRAGMA user_version")[0].int(0)
}

private func tableNames(_ db: SQLiteConnection) throws -> Set<String> {
    Set(try db.query("SELECT name FROM sqlite_master WHERE type IN ('table', 'view')").compactMap { $0.string(0) })
}

private func ftsMatches(_ db: SQLiteConnection, _ phrase: String) throws -> [Int64] {
    try db.query("SELECT rowid FROM items_fts WHERE items_fts MATCH ? ORDER BY rowid", [.text(phrase)])
        .compactMap { $0.int(0) }
}

private func insertItem(_ db: SQLiteConnection, id: Int64, searchText: String) throws {
    try db.run(
        """
        INSERT INTO items(id, kind, checksum, title, search_text, created_at, last_copied_at, byte_size)
        VALUES (?, 'text', ?, 't', ?, 0, 0, 0)
        """,
        [.integer(id), .blob(Data("\(id)".utf8)), .text(searchText)]
    )
}

struct SchemaTests {
    @Test func migratesFreshDatabaseToLatestVersion() throws {
        let db = try SQLiteConnection(path: ":memory:")
        try Schema.migrate(db)

        #expect(try userVersion(db) == Int64(Schema.migrations.count))
        #expect(try tableNames(db).isSuperset(of: ["items", "representations", "items_fts"]))
    }

    /// 大欄位放最後：讀前面的小欄位（篩選、排序）時才不用走大欄位的 overflow 頁；
    /// search_text 在 thumbnail 前面，短詞掃描才不用走縮圖的 overflow 頁。
    @Test func largeColumnsComeLastInItems() throws {
        let db = try SQLiteConnection(path: ":memory:")
        try Schema.migrate(db)
        let columns = try db.query("PRAGMA table_info(items)").compactMap { $0.string(1) }
        #expect(columns.suffix(2) == ["search_text", "thumbnail"])
    }

    @Test func migratingTwiceIsANoOp() throws {
        let db = try SQLiteConnection(path: ":memory:")
        try Schema.migrate(db)
        try Schema.migrate(db)
        #expect(try userVersion(db) == Int64(Schema.migrations.count))
    }

    @Test func refusesDatabaseFromNewerVersion() throws {
        let db = try SQLiteConnection(path: ":memory:")
        try db.execute("PRAGMA user_version = 99")

        #expect(throws: SchemaError.newerThanSupported(found: 99, supported: Schema.migrations.count)) {
            try Schema.migrate(db)
        }
    }

    @Test func failingStepRollsBackOnlyThatStep() throws {
        let db = try SQLiteConnection(path: ":memory:")
        let steps = ["CREATE TABLE a(x)", "CREATE TABLE b(x); CREATE TABLE broken("]

        #expect(throws: SQLiteError.self) { try Schema.migrate(db, migrations: steps) }

        #expect(try userVersion(db) == 1)
        let tables = try tableNames(db)
        #expect(tables.contains("a"))
        #expect(!tables.contains("b"))
    }

    @Test func configureTurnsOnForeignKeys() throws {
        let db = try SQLiteConnection(path: ":memory:")
        try Schema.configure(db)
        #expect(try db.query("PRAGMA foreign_keys")[0].int(0) == 1)
    }

    @Test func searchIndexFollowsInsertUpdateAndDelete() throws {
        let db = try SQLiteConnection(path: ":memory:")
        try Schema.migrate(db)

        try insertItem(db, id: 1, searchText: "剪貼簿管理工具")
        #expect(try ftsMatches(db, "\"貼簿管\"") == [1])

        try db.run("UPDATE items SET search_text = '天氣很好' WHERE id = 1")
        #expect(try ftsMatches(db, "\"貼簿管\"").isEmpty)
        #expect(try ftsMatches(db, "\"天氣很\"") == [1])

        try db.run("DELETE FROM items WHERE id = 1")
        #expect(try ftsMatches(db, "\"天氣很\"").isEmpty)
    }

    @Test func updatingOnlyTimestampsKeepsSearchIndex() throws {
        let db = try SQLiteConnection(path: ":memory:")
        try Schema.migrate(db)
        try insertItem(db, id: 1, searchText: "hello world")

        try db.run("UPDATE items SET last_copied_at = 100, copy_count = copy_count + 1 WHERE id = 1")

        #expect(try ftsMatches(db, "\"llo\"") == [1])
    }
}
