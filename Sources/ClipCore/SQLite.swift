import Foundation
import SQLite3

public struct SQLiteError: Error, Equatable, CustomStringConvertible {
    public let code: Int32
    public let message: String
    public let sql: String?

    public var description: String {
        "SQLite error \(code): \(message)" + (sql.map { " — SQL: \($0)" } ?? "")
    }
}

public enum SQLValue: Equatable, Sendable {
    case null
    case integer(Int64)
    case real(Double)
    case text(String)
    case blob(Data)
}

public struct SQLRow: Sendable {
    let values: [SQLValue]

    public subscript(index: Int) -> SQLValue { values[index] }

    public func int(_ index: Int) -> Int64? {
        if case .integer(let value) = values[index] { return value }
        return nil
    }

    public func double(_ index: Int) -> Double? {
        switch values[index] {
        case .real(let value): value
        case .integer(let value): Double(value)
        default: nil
        }
    }

    public func string(_ index: Int) -> String? {
        if case .text(let value) = values[index] { return value }
        return nil
    }

    public func data(_ index: Int) -> Data? {
        if case .blob(let value) = values[index] { return value }
        return nil
    }
}

/// sqlite3 的薄封裝。不是 thread-safe，只能由單一擁有者（ClipStore actor）使用。
final class SQLiteConnection {
    /// 等同 C 的 SQLITE_TRANSIENT：要求 SQLite 立刻複製綁定的資料。
    private static let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

    static let busyTimeoutMilliseconds: Int32 = 2_000

    private var handle: OpaquePointer?

    /// `readOnly` 時不建立檔案、不允許任何寫入。
    init(path: String, readOnly: Bool = false) throws {
        var db: OpaquePointer?
        let flags = (readOnly ? SQLITE_OPEN_READONLY : SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE) | SQLITE_OPEN_NOMUTEX
        let status = sqlite3_open_v2(path, &db, flags, nil)
        guard status == SQLITE_OK else {
            let message = db.map { String(cString: sqlite3_errmsg($0)) } ?? "cannot open \(path)"
            sqlite3_close_v2(db)
            throw SQLiteError(code: status, message: message, sql: nil)
        }
        // 另一個連線（例如 debug CLI 與 app 同時開著）正在寫入時，等一下再試，而不是馬上丟 SQLITE_BUSY。
        sqlite3_busy_timeout(db, Self.busyTimeoutMilliseconds)
        handle = db
    }

    deinit {
        sqlite3_close_v2(handle)
    }

    func close() {
        sqlite3_close_v2(handle)
        handle = nil
    }

    var lastInsertRowID: Int64 { sqlite3_last_insert_rowid(handle) }
    var changes: Int { Int(sqlite3_changes(handle)) }

    /// 執行一段或多段不需要綁定參數的 SQL。
    func execute(_ sql: String) throws {
        var errorMessage: UnsafeMutablePointer<CChar>?
        let status = sqlite3_exec(handle, sql, nil, nil, &errorMessage)
        guard status == SQLITE_OK else {
            let message = errorMessage.map { String(cString: $0) } ?? "unknown error"
            sqlite3_free(errorMessage)
            throw SQLiteError(code: status, message: message, sql: sql)
        }
    }

    func run(_ sql: String, _ bindings: [SQLValue] = []) throws {
        _ = try query(sql, bindings)
    }

    func query(_ sql: String, _ bindings: [SQLValue] = []) throws -> [SQLRow] {
        var statement: OpaquePointer?
        try check(sqlite3_prepare_v2(handle, sql, -1, &statement, nil), sql)
        defer { sqlite3_finalize(statement) }

        for (offset, value) in bindings.enumerated() {
            try check(bind(value, to: statement, at: Int32(offset + 1)), sql)
        }

        var rows: [SQLRow] = []
        while true {
            let status = sqlite3_step(statement)
            if status == SQLITE_DONE { return rows }
            guard status == SQLITE_ROW else { throw error(status, sql) }
            let columns = sqlite3_column_count(statement)
            rows.append(SQLRow(values: (0..<columns).map { column(statement, $0) }))
        }
    }

    /// 註冊 `contains_text(haystack, needle)`：位元組層級的子字串比對（memchr 加速），比 LIKE 快很多。
    /// 兩邊都 fold 成 NFC 時，位元組相符就等於字元相符；不分大小寫要靠呼叫端先 fold。
    func registerContainsText() throws {
        let flags = SQLITE_UTF8 | SQLITE_DETERMINISTIC | SQLITE_INNOCUOUS
        let status = sqlite3_create_function_v2(handle, "contains_text", 2, flags, nil, containsText, nil, nil, nil)
        guard status == SQLITE_OK else { throw error(status, "contains_text") }
    }

    /// BEGIN IMMEDIATE … COMMIT；body 丟錯時 ROLLBACK 並把錯誤往外丟。
    func transaction<T>(_ body: () throws -> T) throws -> T {
        try execute("BEGIN IMMEDIATE")
        do {
            let result = try body()
            try execute("COMMIT")
            return result
        } catch {
            try? execute("ROLLBACK")
            throw error
        }
    }

    private func bind(_ value: SQLValue, to statement: OpaquePointer?, at index: Int32) -> Int32 {
        switch value {
        case .null:
            sqlite3_bind_null(statement, index)
        case .integer(let int):
            sqlite3_bind_int64(statement, index, int)
        case .real(let double):
            sqlite3_bind_double(statement, index, double)
        case .text(let string):
            // 明確給 UTF-8 長度，字串中間有 NUL 也不會被截斷。
            sqlite3_bind_text(statement, index, string, Int32(string.utf8.count), Self.transient)
        case .blob(let data):
            data.withUnsafeBytes { bytes in
                // 空 Data 的 baseAddress 是 nil，sqlite3_bind_blob 會把它當成 NULL，所以改用 zeroblob。
                guard let base = bytes.baseAddress, !bytes.isEmpty else {
                    return sqlite3_bind_zeroblob(statement, index, 0)
                }
                return sqlite3_bind_blob(statement, index, base, Int32(bytes.count), Self.transient)
            }
        }
    }

    private func column(_ statement: OpaquePointer?, _ index: Int32) -> SQLValue {
        switch sqlite3_column_type(statement, index) {
        case SQLITE_INTEGER:
            return .integer(sqlite3_column_int64(statement, index))
        case SQLITE_FLOAT:
            return .real(sqlite3_column_double(statement, index))
        case SQLITE_TEXT:
            let count = Int(sqlite3_column_bytes(statement, index))
            guard count > 0, let bytes = sqlite3_column_text(statement, index) else { return .text("") }
            return .text(String(decoding: UnsafeBufferPointer(start: bytes, count: count), as: UTF8.self))
        case SQLITE_BLOB:
            let count = Int(sqlite3_column_bytes(statement, index))
            guard count > 0, let bytes = sqlite3_column_blob(statement, index) else { return .blob(Data()) }
            return .blob(Data(bytes: bytes, count: count))
        default:
            return .null
        }
    }

    private func check(_ status: Int32, _ sql: String) throws {
        guard status == SQLITE_OK else { throw error(status, sql) }
    }

    private func error(_ status: Int32, _ sql: String) -> SQLiteError {
        SQLiteError(code: status, message: String(cString: sqlite3_errmsg(handle)), sql: sql)
    }
}

private func containsText(_ context: OpaquePointer?, _ count: Int32, _ arguments: UnsafeMutablePointer<OpaquePointer?>?) {
    guard let arguments,
          sqlite3_value_type(arguments[0]) != SQLITE_NULL,
          sqlite3_value_type(arguments[1]) != SQLITE_NULL
    else {
        sqlite3_result_null(context)
        return
    }
    // 先取 text 再取 bytes，長度才是 UTF-8 的長度。
    let haystack = sqlite3_value_text(arguments[0])
    let haystackLength = Int(sqlite3_value_bytes(arguments[0]))
    let needle = sqlite3_value_text(arguments[1])
    let needleLength = Int(sqlite3_value_bytes(arguments[1]))

    let found: Bool
    if needleLength == 0 {
        found = true
    } else if let haystack, let needle {
        found = contains(haystack, haystackLength, needle, needleLength)
    } else {
        found = false
    }
    sqlite3_result_int(context, found ? 1 : 0)
}

/// 用 memchr（有 SIMD）找 needle 的最後一個位元組，找到再往前比對整段。
/// UTF-8 的中文字最後一個位元組分散在 64 個值裡，ASCII 則是字母本身，都很少誤中。
private func contains(_ haystack: UnsafePointer<UInt8>, _ haystackLength: Int,
                      _ needle: UnsafePointer<UInt8>, _ needleLength: Int) -> Bool {
    guard needleLength <= haystackLength else { return false }
    let last = Int32(needle[needleLength - 1])
    var position = haystack + (needleLength - 1)
    let end = haystack + haystackLength
    while position < end {
        guard let hit = memchr(position, last, end - position) else { return false }
        let candidate = UnsafePointer(hit.assumingMemoryBound(to: UInt8.self))
        if memcmp(candidate - (needleLength - 1), needle, needleLength) == 0 { return true }
        position = candidate + 1
    }
    return false
}
