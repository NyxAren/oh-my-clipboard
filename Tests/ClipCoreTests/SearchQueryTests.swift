import Foundation
import Testing
@testable import ClipCore

private let taipei: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Asia/Taipei")!
    return calendar
}()

/// 2026-10-20 15:30 台北時間
private let now = taipei.date(from: DateComponents(year: 2026, month: 10, day: 20, hour: 15, minute: 30))!

private func taipeiDate(_ year: Int, _ month: Int, _ day: Int) -> Date {
    taipei.date(from: DateComponents(year: year, month: month, day: day))!
}

private func parse(_ input: String) -> SearchQuery {
    SearchQuery.parse(input, now: now, calendar: taipei)
}

struct SearchQueryTests {
    @Test func emptyAndWhitespaceInputIsEmpty() {
        #expect(parse("").isEmpty)
        #expect(parse("   \n\t ").isEmpty)
    }

    @Test func splitsOnWhitespaceAndFoldsTerms() {
        let query = parse("  Café\tRÉSUMÉ  剪貼簿 ")
        #expect(query.terms == ["cafe", "resume", "剪貼簿"])
        #expect(query.apps.isEmpty)
        #expect(query.kinds.isEmpty)
        #expect(query.dateRange == nil)
        #expect(!query.isEmpty)
    }

    @Test func appFilterKeepsRawValue() {
        let query = parse("app:Safari foo APP:com.apple.Notes")
        #expect(query.apps == ["Safari", "com.apple.Notes"])
        #expect(query.terms == ["foo"])
    }

    @Test func appWithoutValueIsText() {
        #expect(parse("app:").terms == ["app:"])
        #expect(parse("app:").apps.isEmpty)
    }

    @Test func typeFilterAcceptsOnlyKnownKinds() {
        let query = parse("type:image TYPE:Link type:image type:video")
        #expect(query.kinds == [.image, .link])
        #expect(query.terms == ["type:video"])
    }

    @Test(arguments: [
        ("date:today", taipeiDate(2026, 10, 20), taipeiDate(2026, 10, 21)),
        ("date:yesterday", taipeiDate(2026, 10, 19), taipeiDate(2026, 10, 20)),
        ("date:7d", taipeiDate(2026, 10, 14), taipeiDate(2026, 10, 21)),
        ("date:30d", taipeiDate(2026, 9, 21), taipeiDate(2026, 10, 21)),
        ("date:2026-02", taipeiDate(2026, 2, 1), taipeiDate(2026, 3, 1)),
        ("DATE:2025-12", taipeiDate(2025, 12, 1), taipeiDate(2026, 1, 1)),
    ])
    func dateFilterUsesLocalCalendarDays(input: String, start: Date, end: Date) {
        let query = parse(input)
        #expect(query.dateRange == start..<end)
        #expect(query.terms.isEmpty)
    }

    @Test(arguments: ["date:tomorrow", "date:2026-13", "date:2026-1", "date:", "date:7"])
    func invalidDateIsText(input: String) {
        let query = parse(input)
        #expect(query.dateRange == nil)
        #expect(query.terms == [TextFolding.fold(input)])
    }

    @Test(arguments: [Calendar.Identifier.republicOfChina, .buddhist, .japanese])
    func monthFilterIsGregorianWhateverTheUserCalendar(identifier: Calendar.Identifier) {
        var calendar = Calendar(identifier: identifier)
        calendar.timeZone = taipei.timeZone
        let query = SearchQuery.parse("date:2026-10", now: now, calendar: calendar)
        #expect(query.dateRange == taipeiDate(2026, 10, 1)..<taipeiDate(2026, 11, 1))
        #expect(SearchQuery.parse("date:today", now: now, calendar: calendar).dateRange
            == taipeiDate(2026, 10, 20)..<taipeiDate(2026, 10, 21))
    }

    @Test func lastDateWins() {
        #expect(parse("date:2026-02 date:today").dateRange == taipeiDate(2026, 10, 20)..<taipeiDate(2026, 10, 21))
    }

    @Test func filtersOnlyQueryIsNotEmpty() {
        #expect(!parse("type:image").isEmpty)
    }
}
