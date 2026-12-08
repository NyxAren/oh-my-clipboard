import Foundation
import SQLite3

public enum ClipStoreError: Error, Equatable {
    case noRepresentations
}

public actor ClipStore {
    /// search_text 最多存幾個字元，避免超大文字拖慢索引。
    static let maxSearchTextLength = 100_000

    private let db: SQLiteConnection

    /// 開啟時發現資料庫損毀、已經把舊檔改名移開時，這裡是移開後的路徑。
    public nonisolated let recoveredFromCorruption: URL?

    public init(path: String, now: Date = .now) throws {
        do {
            db = try Self.open(path)
            recoveredFromCorruption = nil
        } catch let error as SQLiteError where Self.isCorruption(error) && path != ":memory:" {
            recoveredFromCorruption = try Self.moveAside(path, now: now)
            db = try Self.open(path)
        }
    }

    /// 唯讀開啟（`--dump` 用）：不跑 quick_check 復原、不跑 migration，不會修改、改名或建立任何檔案。
    /// 不是資料庫、或版本不是目前版本時直接丟錯。
    public init(readOnlyPath path: String) throws {
        let db = try SQLiteConnection(path: path, readOnly: true)
        do {
            try db.registerContainsText()
            let version = Int(try db.query("PRAGMA user_version")[0].int(0) ?? 0)
            let expected = Schema.migrations.count
            guard version <= expected else { throw SchemaError.newerThanSupported(found: version, supported: expected) }
            guard version == expected else { throw SchemaError.notMigrated(found: version, expected: expected) }
        } catch {
            db.close()
            throw error
        }
        self.db = db
        recoveredFromCorruption = nil
    }

    @discardableResult
    public func upsert(_ clip: NewClip) throws -> UpsertResult {
        try db.transaction { try upsertInTransaction(clip) }
    }

    /// 全部成功才寫入；任何一筆失敗就整批取消。
    @discardableResult
    public func upsertAll(_ clips: [NewClip]) throws -> [UpsertResult] {
        try db.transaction { try clips.map(upsertInTransaction) }
    }

    public func bump(id: Int64, at date: Date) throws {
        try db.run(
            "UPDATE items SET last_copied_at = ?, copy_count = copy_count + 1 WHERE id = ?",
            [.real(date.timeIntervalSince1970), .integer(id)]
        )
    }

    public func delete(id: Int64) throws {
        try db.run("DELETE FROM items WHERE id = ?", [.integer(id)])
    }

    /// 只在那個 id 還是同一份內容時才刪；回傳有沒有刪到。
    @discardableResult
    public func delete(id: Int64, checksum: Data) throws -> Bool {
        try db.run("DELETE FROM items WHERE id = ? AND checksum = ?", [.integer(id), .blob(checksum)])
        return db.changes > 0
    }

    /// 刪除並回傳整筆內容，給 ⌘Z 用；不存在時回 nil。
    public func takeOut(id: Int64) throws -> DeletedClip? {
        try db.transaction {
            guard let row = try db.query(
                "SELECT \(Self.itemColumns), i.checksum, i.search_text FROM items i WHERE i.id = ?", [.integer(id)]
            ).first else { return nil }
            let representations = try representations(of: id)
            try db.run("DELETE FROM items WHERE id = ?", [.integer(id)])
            return DeletedClip(
                item: Self.clipItem(row), checksum: row.data(11) ?? Data(),
                searchText: row.string(12) ?? "", representations: representations
            )
        }
    }

    /// 放回 `takeOut` 拿出來的那筆，回傳它現在的 id。原本的 id 可能已經被新的一筆用掉，所以一律插入新的一列；
    /// 同樣的內容在這期間又被複製過（checksum 已存在）時不重複插入，回傳現有那筆。
    @discardableResult
    public func restore(_ clip: DeletedClip) throws -> Int64 {
        try db.transaction {
            if let existing = try db.query("SELECT id FROM items WHERE checksum = ?", [.blob(clip.checksum)]).first?.int(0) {
                return existing
            }
            let item = clip.item
            try db.run(
                """
                INSERT INTO items(kind, checksum, title, search_text, source_bundle_id, source_app_name,
                                  created_at, last_copied_at, copy_count, byte_size, thumbnail)
                VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                """,
                [
                    .text(item.kind.rawValue), .blob(clip.checksum), .text(item.title), .text(clip.searchText),
                    item.sourceBundleID.map(SQLValue.text) ?? .null, item.sourceAppName.map(SQLValue.text) ?? .null,
                    .real(item.createdAt.timeIntervalSince1970), .real(item.lastCopiedAt.timeIntervalSince1970),
                    .integer(Int64(item.copyCount)), .integer(Int64(item.byteSize)),
                    item.thumbnail.map(SQLValue.blob) ?? .null,
                ]
            )
            let id = db.lastInsertRowID
            try insertRepresentations(clip.representations, for: id)
            return id
        }
    }

    public func item(id: Int64) throws -> ClipItem? {
        try db.query("SELECT \(Self.itemColumns) FROM items i WHERE i.id = ?", [.integer(id)])
            .first.map(Self.clipItem)
    }

    public func representations(of id: Int64) throws -> [Representation] {
        try db.query(
            "SELECT pb_index, uti, data FROM representations WHERE item_id = ? ORDER BY pb_index, ord",
            [.integer(id)]
        ).map { row in
            Representation(
                pbIndex: Int(row.int(0) ?? 0),
                uti: row.string(1) ?? "",
                data: row.data(2) ?? Data()
            )
        }
    }

    /// 只讀某一種類型的資料，例如卡片要的 RTF 或檔案路徑，不必把整筆（可能有大圖）讀出來。
    public func representations(of id: Int64, uti: String) throws -> [Representation] {
        try db.query(
            "SELECT pb_index, data FROM representations WHERE item_id = ? AND uti = ? ORDER BY pb_index, ord",
            [.integer(id), .text(uti)]
        ).map { row in
            Representation(pbIndex: Int(row.int(0) ?? 0), uti: uti, data: row.data(1) ?? Data())
        }
    }

    /// 搜尋歷史，最新的在前。要下一頁時把這頁最後一筆做成 `SearchCursor` 傳進來。
    public func search(_ query: SearchQuery, after cursor: SearchCursor? = nil, limit: Int = 100) throws -> [ClipItem] {
        let built = SearchSQL(query: query, after: cursor, limit: limit)
        return try db.query(built.sql, built.bindings).map(Self.clipItem)
    }

    public func count() throws -> Int {
        Int(try db.query("SELECT count(*) FROM items")[0].int(0) ?? 0)
    }

    /// 最後複製時間早於 `date` 的項目數（縮短保留期限前先問使用者）。
    public func count(copiedBefore date: Date) throws -> Int {
        Int(try db.query("SELECT count(*) FROM items WHERE last_copied_at < ?", [.real(date.timeIntervalSince1970)])[0].int(0) ?? 0)
    }

    /// 資料實際佔用的位元組數（不含可回收的空頁）。
    public func databaseSize() throws -> Int {
        let pages = try db.query("SELECT page_count - freelist_count FROM pragma_page_count(), pragma_freelist_count()")[0].int(0) ?? 0
        let pageSize = try db.query("PRAGMA page_size")[0].int(0) ?? 0
        return Int(pages * pageSize)
    }

    /// 刪除最後複製時間早於 `date` 的項目，然後歸還空間。回傳刪除幾筆。
    @discardableResult
    public func deleteItems(copiedBefore date: Date) throws -> Int {
        let deleted = try db.transaction {
            try db.run("DELETE FROM items WHERE last_copied_at < ?", [.real(date.timeIntervalSince1970)])
            return db.changes
        }
        try db.execute("PRAGMA incremental_vacuum")
        // incremental_vacuum 把搬動的頁面寫進 WAL；TRUNCATE 才會把 WAL 檔縮回 0，磁碟空間真的還回去。
        _ = try db.query("PRAGMA wal_checkpoint(TRUNCATE)")
        return deleted
    }

    /// 從 items 重建全文索引（設定頁的「重建索引」）。
    public func rebuildSearchIndex() throws {
        try db.execute("INSERT INTO items_fts(items_fts) VALUES ('rebuild')")
    }

    // MARK: - 測試用

    func searchText(of id: Int64) throws -> String? {
        try db.query("SELECT search_text FROM items WHERE id = ?", [.integer(id)]).first?.string(0)
    }

    func executeRaw(_ sql: String) throws {
        try db.execute(sql)
    }

    func scalar(_ sql: String) throws -> Int64? {
        try db.query(sql).first?.int(0)
    }

    // MARK: - 內部

    private static func open(_ path: String) throws -> SQLiteConnection {
        let db = try SQLiteConnection(path: path)
        do {
            let check = try db.query("PRAGMA quick_check").first?.string(0)
            guard check == "ok" else {
                throw SQLiteError(code: SQLITE_CORRUPT, message: "quick_check: \(check ?? "no result")", sql: "PRAGMA quick_check")
            }
            try Schema.configure(db)
            try Schema.migrate(db)
            return db
        } catch {
            db.close()
            throw error
        }
    }

    private static func isCorruption(_ error: SQLiteError) -> Bool {
        let primary = error.code & 0xFF
        return primary == SQLITE_CORRUPT || primary == SQLITE_NOTADB
    }

    /// 把資料庫和它的 -wal、-shm 改名成 `<原檔名>.corrupt-<yyyyMMdd-HHmmss>`，回傳主檔的新路徑。
    private static func moveAside(_ path: String, now: Date) throws -> URL {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        let suffix = ".corrupt-" + formatter.string(from: now)

        let fileManager = FileManager.default
        for companion in ["-wal", "-shm"] where fileManager.fileExists(atPath: path + companion) {
            try fileManager.moveItem(atPath: path + companion, toPath: path + companion + suffix)
        }
        let moved = URL(fileURLWithPath: path + suffix)
        try fileManager.moveItem(at: URL(fileURLWithPath: path), to: moved)
        return moved
    }

    /// 讀 ClipItem 的欄位，查詢時 items 一律取別名 `i`。
    static let itemColumns = """
        i.id, i.kind, i.title, i.source_bundle_id, i.source_app_name, i.created_at, i.last_copied_at, \
        i.copy_count, i.byte_size, i.thumbnail, length(i.search_text)
        """

    static func clipItem(_ row: SQLRow) -> ClipItem {
        ClipItem(
            id: row.int(0) ?? 0,
            kind: ClipKind(rawValue: row.string(1) ?? "") ?? .text,
            title: row.string(2) ?? "",
            sourceBundleID: row.string(3),
            sourceAppName: row.string(4),
            createdAt: Date(timeIntervalSince1970: row.double(5) ?? 0),
            lastCopiedAt: Date(timeIntervalSince1970: row.double(6) ?? 0),
            copyCount: Int(row.int(7) ?? 0),
            byteSize: Int(row.int(8) ?? 0),
            thumbnail: row.data(9),
            textLength: Int(row.int(10) ?? 0)
        )
    }

    private func upsertInTransaction(_ clip: NewClip) throws -> UpsertResult {
        guard !clip.representations.isEmpty else { throw ClipStoreError.noRepresentations }
        let copiedAt = SQLValue.real(clip.copiedAt.timeIntervalSince1970)
        let bundleID = clip.sourceBundleID.map(SQLValue.text) ?? .null
        let appName = clip.sourceAppName.map(SQLValue.text) ?? .null

        if let existing = try db.query("SELECT id FROM items WHERE checksum = ?", [.blob(clip.checksum)])
            .first?.int(0)
        {
            try db.run(
                """
                UPDATE items SET last_copied_at = ?, copy_count = copy_count + 1,
                  source_bundle_id = ?, source_app_name = ?
                WHERE id = ?
                """,
                [copiedAt, bundleID, appName, .integer(existing)]
            )
            return .bumped(existing)
        }

        let searchText = String(TextFolding.fold(clip.searchText).prefix(Self.maxSearchTextLength))
        try db.run(
            """
            INSERT INTO items(kind, checksum, title, search_text, source_bundle_id, source_app_name,
                              created_at, last_copied_at, byte_size, thumbnail)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            """,
            [
                .text(clip.kind.rawValue), .blob(clip.checksum), .text(clip.title), .text(searchText),
                bundleID, appName, copiedAt, copiedAt, .integer(Int64(clip.byteSize)),
                clip.thumbnail.map(SQLValue.blob) ?? .null,
            ]
        )
        let id = db.lastInsertRowID
        try insertRepresentations(clip.representations, for: id)
        return .inserted(id)
    }

    /// ord 保留擷取時的類型順序：剪貼簿類型由保真度高到低排列，貼回時要照原順序寫。
    private func insertRepresentations(_ representations: [Representation], for id: Int64) throws {
        for (ord, rep) in representations.enumerated() {
            try db.run(
                "INSERT INTO representations(item_id, pb_index, uti, ord, data) VALUES (?, ?, ?, ?, ?)",
                [.integer(id), .integer(Int64(rep.pbIndex)), .text(rep.uti), .integer(Int64(ord)), .blob(rep.data)]
            )
        }
    }
}
