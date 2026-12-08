import AppKit
import Testing
@testable import ClipMac

struct ShelfPanelTests {
    @Test func sitsAtTheBottomOfTheVisibleFrameWithMargins() {
        let frame = ShelfPanel.frame(in: NSRect(x: 0, y: 80, width: 1512, height: 862))
        #expect(frame == NSRect(x: 16, y: 96, width: 1480, height: 304))
    }

    @Test func followsScreensWithOffsetOrigins() {
        let frame = ShelfPanel.frame(in: NSRect(x: -1920, y: 0, width: 1920, height: 1055))
        #expect(frame == NSRect(x: -1904, y: 16, width: 1888, height: 304))
    }

    @Test func panelCanBecomeKeyWithoutActivatingTheApp() {
        let panel = ShelfPanel()
        #expect(panel.canBecomeKey)
        #expect(!panel.canBecomeMain)
        #expect(panel.styleMask.contains(.nonactivatingPanel))
    }

    @Test func keyHandlerCanSwallowKeys() throws {
        let panel = ShelfPanel()
        var seen: [UInt16] = []
        panel.keyHandler = { seen.append($0.keyCode); return true }
        let event = try #require(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0,
                                                  windowNumber: panel.windowNumber, context: nil, characters: "a",
                                                  charactersIgnoringModifiers: "a", isARepeat: false, keyCode: 0))
        panel.sendEvent(event)
        #expect(seen == [0])
    }
}

/// 焦點以真正的 first responder 為準：用滑鼠點進搜尋框不會觸發 controlTextDidBeginEditing，
/// 若靠通知，下一個 ⌫ 會被當成卡片列的「刪除這筆」。
struct ShelfFocusTests {
    @Test func searchFieldEditingMeansSearchFocus() {
        let panel = ShelfPanel()
        let field = ShelfSearchField()
        panel.contentView = field
        #expect(panel.makeFirstResponder(field))
        #expect(ShelfFocus.current(in: panel, searchField: field) == .search)
    }

    @Test func anythingElseMeansCardFocus() {
        let panel = ShelfPanel()
        let field = ShelfSearchField()
        panel.contentView = field
        panel.makeFirstResponder(nil)
        #expect(ShelfFocus.current(in: panel, searchField: field) == .cards)
    }
}
