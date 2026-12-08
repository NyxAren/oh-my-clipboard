import Foundation

/// 歷史保留多久（設定頁的「保留期限」）。
public enum RetentionPeriod: String, CaseIterable, Sendable {
    case day, week, month, year, forever

    /// 預設一年：使用者在意資料庫膨脹，但更不希望歷史默默消失；設定頁會顯示佔用的空間。
    public static let defaultPeriod = RetentionPeriod.year

    /// 最後複製時間早於這個時間點的項目要刪掉；永久保留時是 nil。用本地日曆往回算（一個月前、一年前）。
    public func cutoff(before now: Date, calendar: Calendar) -> Date? {
        switch self {
        case .day: calendar.date(byAdding: .day, value: -1, to: now)
        case .week: calendar.date(byAdding: .day, value: -7, to: now)
        case .month: calendar.date(byAdding: .month, value: -1, to: now)
        case .year: calendar.date(byAdding: .year, value: -1, to: now)
        case .forever: nil
        }
    }
}
