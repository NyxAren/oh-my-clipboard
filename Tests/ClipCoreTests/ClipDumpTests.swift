import Foundation
import Testing
@testable import ClipCore

private func item(
    id: Int64, kind: ClipKind, title: String, app: String?, bundle: String? = nil,
    copied: TimeInterval, count: Int = 1, bytes: Int
) -> ClipItem {
    ClipItem(
        id: id, kind: kind, title: title, sourceBundleID: bundle, sourceAppName: app,
        createdAt: Date(timeIntervalSince1970: copied), lastCopiedAt: Date(timeIntervalSince1970: copied),
        copyCount: count, byteSize: bytes, thumbnail: nil
    )
}

struct ClipDumpTests {
    let taipei = TimeZone(identifier: "Asia/Taipei")!

    @Test func formatsHeaderAndOneLinePerItem() {
        let items = [
            item(id: 12, kind: .text, title: "hello\n  world\tagain", app: "備忘錄", copied: 1_800_000_000, count: 3, bytes: 18),
            item(id: 7, kind: .image, title: "640×480", app: nil, bundle: "com.example.x", copied: 1_799_999_000, bytes: 123_456),
            item(id: 2, kind: .link, title: "https://a.com", app: nil, copied: 1_799_000_000, bytes: 13),
        ]
        let output = ClipDump.format(items, total: 40, timeZone: taipei)
        #expect(output == """
        40 items, showing the latest 3
        #12  text   2027-01-15 16:00:00  ×3      18 B  備忘錄  hello world again
        #7   image  2027-01-15 15:43:20  ×1  123456 B  com.example.x  640×480
        #2   link   2027-01-04 02:13:20  ×1      13 B  -  https://a.com

        """)
    }

    @Test func emptyStore() {
        #expect(ClipDump.format([], total: 0, timeZone: taipei) == "0 items\n")
    }

    @Test func longTitlesAreCut() {
        let output = ClipDump.format(
            [item(id: 1, kind: .text, title: String(repeating: "長", count: 100), app: "a", copied: 0, bytes: 1)],
            total: 1, timeZone: taipei
        )
        #expect(output.hasSuffix(String(repeating: "長", count: 60) + "…\n"))
    }
}
