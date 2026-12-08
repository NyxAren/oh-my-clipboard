import Foundation

/// `--dump` 的輸出格式：一行一筆，給人看、也方便 grep。
public enum ClipDump {
    static let maxTitleLength = 60

    public static func format(_ items: [ClipItem], total: Int, timeZone: TimeZone = .current) -> String {
        guard !items.isEmpty else { return "\(total) items\n" }

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let dateStyle = Date.VerbatimFormatStyle(
            format: "\(year: .defaultDigits)-\(month: .twoDigits)-\(day: .twoDigits) \(hour: .twoDigits(clock: .twentyFourHour, hourCycle: .zeroBased)):\(minute: .twoDigits):\(second: .twoDigits)",
            locale: Locale(identifier: "en_US_POSIX"), timeZone: timeZone, calendar: calendar
        )

        let idWidth = items.map { "#\($0.id)".count }.max() ?? 0
        let kindWidth = ClipKind.allCases.map(\.rawValue.count).max() ?? 0
        let countWidth = items.map { "×\($0.copyCount)".count }.max() ?? 0
        let bytesWidth = items.map { String($0.byteSize).count }.max() ?? 0

        var output = "\(total) items, showing the latest \(items.count)\n"
        for item in items {
            let columns = [
                pad("#\(item.id)", idWidth),
                pad(item.kind.rawValue, kindWidth),
                item.lastCopiedAt.formatted(dateStyle),
                pad("×\(item.copyCount)", countWidth),
                padLeft(String(item.byteSize), bytesWidth) + " B",
                item.sourceAppName ?? item.sourceBundleID ?? "-",
                oneLine(item.title),
            ]
            output += columns.joined(separator: "  ") + "\n"
        }
        return output
    }

    private static func pad(_ text: String, _ width: Int) -> String {
        text + String(repeating: " ", count: max(0, width - text.count))
    }

    private static func padLeft(_ text: String, _ width: Int) -> String {
        String(repeating: " ", count: max(0, width - text.count)) + text
    }

    private static func oneLine(_ title: String) -> String {
        let collapsed = title.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        return collapsed.count > maxTitleLength ? collapsed.prefix(maxTitleLength) + "…" : collapsed
    }
}
