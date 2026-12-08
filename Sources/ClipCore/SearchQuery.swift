import Foundation

/// 搜尋框輸入解析後的結果。文字詞已經 fold 過；篩選條件各自獨立。
public struct SearchQuery: Equatable, Sendable {
    public var terms: [String] = []
    /// `app:` 的值，保留原樣；比對時不分大小寫、前綴相符。
    public var apps: [String] = []
    public var kinds: [ClipKind] = []
    /// 依 last_copied_at 篩選的半開區間。
    public var dateRange: Range<Date>?

    public var isEmpty: Bool {
        terms.isEmpty && apps.isEmpty && kinds.isEmpty && dateRange == nil
    }

    public static func parse(_ input: String, now: Date = .now, calendar: Calendar = .current) -> SearchQuery {
        var query = SearchQuery()
        for token in input.split(whereSeparator: \.isWhitespace).map(String.init) {
            if !query.applyFilter(token, now: now, calendar: calendar) {
                let term = TextFolding.fold(token)
                if !term.isEmpty { query.terms.append(term) }
            }
        }
        return query
    }

    /// 是有效的篩選詞就套用並回傳 true；否則回傳 false，交給呼叫端當文字詞。
    private mutating func applyFilter(_ token: String, now: Date, calendar: Calendar) -> Bool {
        guard let colon = token.firstIndex(of: ":") else { return false }
        let key = token[..<colon].lowercased()
        let value = String(token[token.index(after: colon)...])
        guard !value.isEmpty else { return false }

        switch key {
        case "app":
            apps.append(value)
            return true
        case "type":
            guard let kind = ClipKind(rawValue: value.lowercased()) else { return false }
            if !kinds.contains(kind) { kinds.append(kind) }
            return true
        case "date":
            guard let range = Self.dateRange(value.lowercased(), now: now, calendar: calendar) else { return false }
            dateRange = range
            return true
        default:
            return false
        }
    }

    private static func dateRange(_ value: String, now: Date, calendar: Calendar) -> Range<Date>? {
        let today = calendar.startOfDay(for: now)
        func day(_ offset: Int) -> Date? { calendar.date(byAdding: .day, value: offset, to: today) }

        switch value {
        case "today": return day(1).map { today..<$0 }
        case "yesterday": return day(-1).map { $0..<today }
        case "7d": return lastDays(7)
        case "30d": return lastDays(30)
        default: return month(value, calendar: calendar)
        }

        /// 含今天在內的最近 n 天。
        func lastDays(_ count: Int) -> Range<Date>? {
            guard let start = day(1 - count), let end = day(1) else { return nil }
            return start..<end
        }
    }

    /// `YYYY-MM`，月份 01–12。一律是西元年，即使使用者的系統曆法是民國曆、佛曆或和曆；只沿用時區。
    private static func month(_ value: String, calendar userCalendar: Calendar) -> Range<Date>? {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = userCalendar.timeZone
        let parts = value.split(separator: "-", omittingEmptySubsequences: false)
        guard parts.count == 2, parts[0].count == 4, parts[1].count == 2,
              parts.allSatisfy({ $0.allSatisfy(\.isASCII) && $0.allSatisfy(\.isNumber) }),
              let year = Int(parts[0]), let month = Int(parts[1]), (1...12).contains(month),
              let start = calendar.date(from: DateComponents(year: year, month: month, day: 1)),
              let end = calendar.date(byAdding: .month, value: 1, to: start)
        else { return nil }
        return start..<end
    }
}
