import Foundation

/// 把 SearchQuery 轉成 SQL。所有使用者輸入都走參數綁定。
struct SearchSQL {
    /// 少於這麼多個 Unicode scalar 的詞，trigram 索引用不上，改用 contains_text 逐筆比對。
    static let minFTSTermLength = 3

    private(set) var sql: String
    private(set) var bindings: [SQLValue]

    init(query: SearchQuery, after cursor: SearchCursor?, limit: Int) {
        var conditions: [String] = []
        var bindings: [SQLValue] = []

        let (long, short) = Self.partition(query.terms)
        if !long.isEmpty {
            // `+` 讓規劃器不拿 FTS 結果當驅動表（那樣要撈出全部命中再排序），
            // 而是沿時間索引往回掃、逐筆查是否命中，湊滿一頁就停。
            conditions.append("+i.id IN (SELECT rowid FROM items_fts WHERE items_fts MATCH ?)")
            bindings.append(.text(long.map(Self.ftsPhrase).joined(separator: " AND ")))
        }
        for term in short {
            conditions.append("contains_text(i.search_text, ?)")
            bindings.append(.text(term))
        }
        if !query.apps.isEmpty {
            let clauses = query.apps.map { _ in
                "i.source_bundle_id LIKE ? ESCAPE '\\' OR i.source_app_name LIKE ? ESCAPE '\\'"
            }
            conditions.append("(\(clauses.joined(separator: " OR ")))")
            for app in query.apps {
                let pattern = SQLValue.text("\(Self.escapeLike(app))%")
                bindings += [pattern, pattern]
            }
        }
        if !query.kinds.isEmpty {
            conditions.append("i.kind IN (\(query.kinds.map { _ in "?" }.joined(separator: ", ")))")
            bindings += query.kinds.map { .text($0.rawValue) }
        }
        if let range = query.dateRange {
            conditions.append("i.last_copied_at >= ? AND i.last_copied_at < ?")
            bindings += [.real(range.lowerBound.timeIntervalSince1970), .real(range.upperBound.timeIntervalSince1970)]
        }
        if let cursor {
            conditions.append("(i.last_copied_at, i.id) < (?, ?)")
            bindings += [.real(cursor.lastCopiedAt.timeIntervalSince1970), .integer(cursor.id)]
        }

        let whereClause = conditions.isEmpty ? "" : "WHERE " + conditions.joined(separator: " AND ")
        sql = """
            SELECT \(ClipStore.itemColumns) FROM items i \(whereClause)
            ORDER BY i.last_copied_at DESC, i.id DESC LIMIT ?
            """
        bindings.append(.integer(Int64(limit)))
        self.bindings = bindings
    }

    private static func partition(_ terms: [String]) -> (long: [String], short: [String]) {
        (terms.filter { $0.unicodeScalars.count >= minFTSTermLength },
         terms.filter { $0.unicodeScalars.count < minFTSTermLength })
    }

    /// 包成 FTS5 phrase，內容的 `"` 寫成 `""`，運算子與萬用字元都會被當成字面文字。
    static func ftsPhrase(_ term: String) -> String {
        "\"" + term.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }

    static func escapeLike(_ text: String) -> String {
        text.replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "%", with: "\\%")
            .replacingOccurrences(of: "_", with: "\\_")
    }
}
