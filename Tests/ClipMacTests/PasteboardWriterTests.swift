import AppKit
import Testing
@testable import ClipMac

struct PasteboardWriterTests {
    @Test(arguments: ["hello", "中文測試", "emoji 🧷 + 注音ㄅㄆㄇ", "line1\nline2\ttab"])
    func roundTripsPlainText(text: String) {
        let pasteboard = makeTestPasteboard()
        PasteboardWriter.writePlainText(text, to: pasteboard)
        #expect(pasteboard.string(forType: .string) == text)
    }

    @Test func replacesPreviousContentsAndReturnsNewChangeCount() {
        let pasteboard = makeTestPasteboard()
        pasteboard.clearContents()
        pasteboard.setData(Data([1, 2, 3]), forType: .png)
        let before = pasteboard.changeCount

        let count = PasteboardWriter.writePlainText("new", to: pasteboard)

        #expect(count == pasteboard.changeCount)
        #expect(count > before)
        #expect(pasteboard.data(forType: .png) == nil)
        #expect(pasteboard.string(forType: .string) == "new")
    }
}
