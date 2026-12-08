import Foundation
import Testing
@testable import ClipCore

struct SQLiteTests {
    @Test func bindsAndReadsBackEveryValueType() throws {
        let db = try SQLiteConnection(path: ":memory:")
        try db.execute("CREATE TABLE t(i INTEGER, r REAL, s TEXT, b BLOB, n TEXT)")
        try db.run(
            "INSERT INTO t VALUES (?, ?, ?, ?, ?)",
            [.integer(42), .real(1.5), .text("中文 🧷"), .blob(Data([0, 1, 255])), .null]
        )

        let rows = try db.query("SELECT i, r, s, b, n FROM t")

        #expect(rows.count == 1)
        #expect(rows[0].int(0) == 42)
        #expect(rows[0].double(1) == 1.5)
        #expect(rows[0].string(2) == "中文 🧷")
        #expect(rows[0].data(3) == Data([0, 1, 255]))
        #expect(rows[0][4] == .null)
        #expect(rows[0].string(4) == nil)
    }

    @Test func emptyBlobReadsBackAsEmptyData() throws {
        let db = try SQLiteConnection(path: ":memory:")
        try db.execute("CREATE TABLE t(b BLOB NOT NULL)")
        try db.run("INSERT INTO t VALUES (?)", [.blob(Data())])
        #expect(try db.query("SELECT b FROM t")[0].data(0) == Data())
    }

    @Test func textWithEmbeddedNULRoundTrips() throws {
        let db = try SQLiteConnection(path: ":memory:")
        try db.execute("CREATE TABLE t(s TEXT)")
        try db.run("INSERT INTO t VALUES (?)", [.text("before\u{0}after")])
        #expect(try db.query("SELECT s FROM t")[0].string(0) == "before\u{0}after")
    }

    @Test func errorsCarryCodeMessageAndSQL() throws {
        let db = try SQLiteConnection(path: ":memory:")
        #expect {
            try db.run("INSERT INTO missing VALUES (1)")
        } throws: { error in
            guard let error = error as? SQLiteError else { return false }
            return error.code == 1 && error.message.contains("missing") && error.sql == "INSERT INTO missing VALUES (1)"
        }
    }

    @Test func transactionRollsBackWhenBodyThrows() throws {
        let db = try SQLiteConnection(path: ":memory:")
        try db.execute("CREATE TABLE t(x INTEGER)")
        struct Boom: Error {}

        #expect(throws: Boom.self) {
            try db.transaction {
                try db.run("INSERT INTO t VALUES (1)")
                throw Boom()
            }
        }

        #expect(try db.query("SELECT count(*) FROM t")[0].int(0) == 0)
    }

    @Test func transactionCommitsAndReturnsValue() throws {
        let db = try SQLiteConnection(path: ":memory:")
        try db.execute("CREATE TABLE t(x INTEGER)")

        let id = try db.transaction {
            try db.run("INSERT INTO t VALUES (7)")
            return db.lastInsertRowID
        }

        #expect(id == 1)
        #expect(try db.query("SELECT x FROM t")[0].int(0) == 7)
    }

    @Test func changesReportsAffectedRows() throws {
        let db = try SQLiteConnection(path: ":memory:")
        try db.execute("CREATE TABLE t(x INTEGER); INSERT INTO t VALUES (1), (2), (3)")
        try db.run("DELETE FROM t WHERE x >= ?", [.integer(2)])
        #expect(db.changes == 2)
    }

    @Test func openingADirectoryFails() {
        #expect(throws: SQLiteError.self) {
            _ = try SQLiteConnection(path: FileManager.default.temporaryDirectory.path)
        }
    }
}
