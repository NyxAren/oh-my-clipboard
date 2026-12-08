import ClipCore
import Foundation

/// 卡片上的文字：種類名稱、相對時間、字數與大小。語言與格式跟著介面語言（`L10n`）。
enum CardFormatting {
    static func label(_ kind: ClipKind) -> String {
        switch kind {
        case .text: localized("Text")
        case .rich: localized("Rich Text")
        case .link: localized("Link")
        case .image: localized("Image")
        case .file: localized("File")
        }
    }

    /// 一分鐘以內（含未來的時間戳）是「剛剛」，其餘照系統的格式，例如「3 minutes ago」、「3分鐘前」。
    static func relativeTime(_ date: Date, now: Date = .now) -> String {
        let seconds = now.timeIntervalSince(date)
        guard seconds >= 60 else { return localized("Just now") }
        let formatter = RelativeDateTimeFormatter()
        formatter.locale = L10n.locale
        formatter.unitsStyle = .full
        return formatter.localizedString(fromTimeInterval: -seconds)
    }

    static func characterCount(_ count: Int) -> String {
        localized("\(count) characters")
    }

    static func byteCount(_ bytes: Int) -> String {
        // 系統的中文格式在 1 KB 以下會寫成「byte」，自己翻。
        guard bytes >= 1_000 else { return localized("\(bytes) bytes") }
        return Int64(bytes).formatted(.byteCount(style: .file).locale(L10n.locale))
    }
}
