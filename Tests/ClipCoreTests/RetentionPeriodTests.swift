import Foundation
import Testing
@testable import ClipCore

struct RetentionPeriodTests {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Taipei")!
        return calendar
    }
    private let now = ISO8601DateFormatter().date(from: "2026-03-31T12:00:00+08:00")!

    @Test func cutoffsCountBackInTheLocalCalendar() {
        let format = ISO8601DateFormatter()
        format.timeZone = TimeZone(identifier: "Asia/Taipei")
        #expect(RetentionPeriod.day.cutoff(before: now, calendar: calendar).map(format.string) == "2026-03-30T12:00:00+08:00")
        #expect(RetentionPeriod.week.cutoff(before: now, calendar: calendar).map(format.string) == "2026-03-24T12:00:00+08:00")
        #expect(RetentionPeriod.month.cutoff(before: now, calendar: calendar).map(format.string) == "2026-02-28T12:00:00+08:00")
        #expect(RetentionPeriod.year.cutoff(before: now, calendar: calendar).map(format.string) == "2025-03-31T12:00:00+08:00")
    }

    @Test func foreverHasNoCutoff() {
        #expect(RetentionPeriod.forever.cutoff(before: now, calendar: calendar) == nil)
    }

    @Test func defaultIsAYear() {
        #expect(RetentionPeriod.defaultPeriod == .year)
    }
}
