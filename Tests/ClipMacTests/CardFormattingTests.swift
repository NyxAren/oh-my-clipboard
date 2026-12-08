import ClipCore
import Foundation
import Testing
@testable import ClipMac

nonisolated private let relativeCases: [(TimeInterval, String)] = [
    (0, "Just now"), (59, "Just now"), (60, "1 minute ago"), (180, "3 minutes ago"), (7_200, "2 hours ago"),
    (93_600, "1 day ago"), (3_456_000, "1 month ago"),
]

struct CardFormattingTests {
    let now = Date(timeIntervalSince1970: 1_800_000_000)

    @Test(arguments: relativeCases)
    func relativeTime(secondsAgo: TimeInterval, expected: String) {
        #expect(CardFormatting.relativeTime(now.addingTimeInterval(-secondsAgo), now: now) == expected)
    }

    @Test func futureDatesSayJustNow() {
        // 時鐘被調過、或另一台機器寫入的時間戳；不要顯示「1 分鐘後」。
        #expect(CardFormatting.relativeTime(now.addingTimeInterval(120), now: now) == "Just now")
    }

    @Test func kindLabels() {
        #expect(ClipKind.allCases.map(CardFormatting.label) == ["Text", "Rich Text", "Link", "Image", "File"])
    }

    @Test func characterCount() {
        #expect(CardFormatting.characterCount(1) == "1 character")
        #expect(CardFormatting.characterCount(10) == "10 characters")
        #expect(CardFormatting.characterCount(12_345) == "12,345 characters")
    }

    @Test func byteCount() {
        #expect(CardFormatting.byteCount(2_400_000) == "2.4 MB")
        #expect(CardFormatting.byteCount(900) == "900 bytes")
        #expect(CardFormatting.byteCount(1) == "1 byte")
    }
}
