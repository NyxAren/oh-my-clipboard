import CoreGraphics
import Testing
@testable import ClipMac

struct KeyEventsTests {
    @Test func commandVIsKeyDownThenKeyUpOnVirtualKeyNine() {
        let events = KeyEvents.commandV()
        #expect(events.map(\.type) == [.keyDown, .keyUp])
        #expect(events.allSatisfy { $0.getIntegerValueField(.keyboardEventKeycode) == 9 })
    }

    @Test func commandVCarriesOnlyTheCommandModifier() {
        let mask: CGEventFlags = [.maskCommand, .maskShift, .maskAlternate, .maskControl]
        for event in KeyEvents.commandV() {
            #expect(event.flags.intersection(mask) == .maskCommand)
        }
    }
}
