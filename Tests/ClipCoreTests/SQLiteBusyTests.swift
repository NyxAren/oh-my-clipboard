import Foundation
import Testing
@testable import ClipCore

struct SQLiteBusyTests {
    /// app 正在寫入時，debug CLI 的第二個連線要等一下，而不是馬上丟 SQLITE_BUSY。
    @Test func secondConnectionWaitsForWriterInsteadOfFailing() async throws {
        try await withTemporaryDirectory { directory in
            let path = directory.appendingPathComponent("busy.sqlite").path
            let writer = try SQLiteConnection(path: path)
            try writer.execute("PRAGMA journal_mode = WAL; CREATE TABLE t(x)")
            try writer.execute("BEGIN IMMEDIATE; INSERT INTO t VALUES (1)")

            let other = Task.detached {
                let connection = try SQLiteConnection(path: path)
                try connection.run("INSERT INTO t VALUES (2)")
            }
            try await Task.sleep(for: .milliseconds(200))
            try writer.execute("COMMIT")

            try await other.value
            #expect(try writer.query("SELECT count(*) FROM t")[0].int(0) == 2)
        }
    }
}
