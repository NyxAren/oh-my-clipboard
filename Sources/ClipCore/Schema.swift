public enum SchemaError: Error, Equatable {
    case newerThanSupported(found: Int, supported: Int)
    /// 唯讀開啟時遇到還沒升級到目前版本的 DB（唯讀不能跑 migration）。
    case notMigrated(found: Int, expected: Int)
}

enum Schema {
    /// WAL 檔在 checkpoint 後最多保留這麼大；SQLite 預設永遠不縮，一次大量寫入就會一直佔著磁碟。
    static let journalSizeLimit: Int64 = 16 * 1024 * 1024

    /// 依序執行的 migration；第 N 個（從 1 算）執行完後 `user_version` 就是 N。
    /// 已經發布的步驟不能再改，只能往後加。
    /// items 的大欄位放最後：讀前面的小欄位（篩選、排序）時不用走大欄位的 overflow 頁；
    /// search_text 在 thumbnail 前面，短詞掃描才不用走縮圖的 overflow 頁。
    static let migrations: [String] = [
        """
        CREATE TABLE items(
          id               INTEGER PRIMARY KEY,
          kind             TEXT NOT NULL CHECK(kind IN ('text','rich','link','image','file')),
          checksum         BLOB NOT NULL UNIQUE,
          title            TEXT NOT NULL,
          source_bundle_id TEXT,
          source_app_name  TEXT,
          created_at       REAL NOT NULL,
          last_copied_at   REAL NOT NULL,
          copy_count       INTEGER NOT NULL DEFAULT 1,
          byte_size        INTEGER NOT NULL,
          search_text      TEXT NOT NULL,
          thumbnail        BLOB
        );
        CREATE INDEX items_recent ON items(last_copied_at);
        CREATE INDEX items_kind   ON items(kind, last_copied_at);
        CREATE INDEX items_app    ON items(source_bundle_id, last_copied_at);

        CREATE TABLE representations(
          item_id  INTEGER NOT NULL REFERENCES items(id) ON DELETE CASCADE,
          pb_index INTEGER NOT NULL,
          uti      TEXT NOT NULL,
          ord      INTEGER NOT NULL,
          data     BLOB NOT NULL,
          PRIMARY KEY(item_id, pb_index, uti)
        ) WITHOUT ROWID;

        CREATE VIRTUAL TABLE items_fts USING fts5(
          search_text, content='items', content_rowid='id', tokenize='trigram'
        );
        CREATE TRIGGER items_ai AFTER INSERT ON items BEGIN
          INSERT INTO items_fts(rowid, search_text) VALUES (new.id, new.search_text);
        END;
        CREATE TRIGGER items_ad AFTER DELETE ON items BEGIN
          INSERT INTO items_fts(items_fts, rowid, search_text) VALUES ('delete', old.id, old.search_text);
        END;
        CREATE TRIGGER items_au AFTER UPDATE OF search_text ON items BEGIN
          INSERT INTO items_fts(items_fts, rowid, search_text) VALUES ('delete', old.id, old.search_text);
          INSERT INTO items_fts(rowid, search_text) VALUES (new.id, new.search_text);
        END;
        """,
    ]

    /// 每次開啟連線都要設定。這些 PRAGMA 在交易裡無效，所以不放進 migration。
    /// 索引都是遞增：倒著掃剛好是搜尋要的 `last_copied_at DESC, id DESC`（rowid 是索引隱含的最後一欄）。
    /// auto_vacuum 只有在還沒建任何表之前設定才有效，所以要在 migrate 之前呼叫。
    static func configure(_ db: SQLiteConnection) throws {
        try db.registerContainsText()
        try db.execute("PRAGMA auto_vacuum = INCREMENTAL")
        _ = try db.query("PRAGMA journal_mode = WAL")
        _ = try db.query("PRAGMA journal_size_limit = \(journalSizeLimit)")
        try db.execute("PRAGMA foreign_keys = ON")
    }

    static func migrate(_ db: SQLiteConnection) throws {
        try migrate(db, migrations: migrations)
    }

    static func migrate(_ db: SQLiteConnection, migrations: [String]) throws {
        let current = Int(try db.query("PRAGMA user_version")[0].int(0) ?? 0)
        guard current <= migrations.count else {
            throw SchemaError.newerThanSupported(found: current, supported: migrations.count)
        }
        guard current < migrations.count else { return }
        for version in (current + 1)...migrations.count {
            try db.transaction {
                try db.execute(migrations[version - 1])
                try db.execute("PRAGMA user_version = \(version)")
            }
        }
    }
}
