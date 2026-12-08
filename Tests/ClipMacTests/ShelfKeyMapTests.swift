import AppKit
import Testing
@testable import ClipMac

nonisolated private let cardCases: [(KeyPress, ShelfAction)] = [
    (KeyPress(keyCode: 123), .move(-1)),
    (KeyPress(keyCode: 124), .move(1)),
    (KeyPress(keyCode: 126, modifiers: .command), .first),
    (KeyPress(keyCode: 125, modifiers: .command), .last),
    (KeyPress(keyCode: 51), .delete),
    (KeyPress(keyCode: 117), .delete),
    (KeyPress(keyCode: 36), .paste(plainText: false)),
    (KeyPress(keyCode: 76), .paste(plainText: false)),
    (KeyPress(keyCode: 36, modifiers: .shift), .paste(plainText: true)),
    (KeyPress(keyCode: 48), .focusSearch),
    (KeyPress(keyCode: 3, characters: "f", modifiers: .command), .focusSearch),
    (KeyPress(keyCode: 8, characters: "c", modifiers: .command), .copy),
    (KeyPress(keyCode: 49, characters: " "), .togglePreview),
    (KeyPress(keyCode: 6, characters: "z", modifiers: .command), .undo),
    (KeyPress(keyCode: 43, characters: ",", modifiers: .command), .openSettings),
    (KeyPress(keyCode: 18, characters: "1", modifiers: .command), .pasteIndex(0, plainText: false)),
    (KeyPress(keyCode: 25, characters: "(", modifiers: [.command, .shift]), .pasteIndex(8, plainText: true)),
    (KeyPress(keyCode: 53), .close),
    (KeyPress(keyCode: 0, characters: "a"), .startTyping),
    (KeyPress(keyCode: 0, characters: "å", modifiers: .option), .startTyping),
    (KeyPress(keyCode: 0, characters: "a", modifiers: .control), .ignore),
    (KeyPress(keyCode: 126), .ignore),
]

nonisolated private let searchCases: [(KeyPress, ShelfAction)] = [
    (KeyPress(keyCode: 123), .passThrough),
    (KeyPress(keyCode: 51), .passThrough),
    (KeyPress(keyCode: 49, characters: " "), .passThrough),
    (KeyPress(keyCode: 36), .paste(plainText: false)),
    (KeyPress(keyCode: 36, modifiers: .shift), .paste(plainText: true)),
    (KeyPress(keyCode: 48), .focusCards),
    (KeyPress(keyCode: 53), .close),
    (KeyPress(keyCode: 19, characters: "2", modifiers: .command), .pasteIndex(1, plainText: false)),
    (KeyPress(keyCode: 8, characters: "c", modifiers: .command), .editCommand(#selector(NSText.copy(_:)))),
    (KeyPress(keyCode: 9, characters: "v", modifiers: .command), .editCommand(#selector(NSText.paste(_:)))),
    (KeyPress(keyCode: 0, characters: "a", modifiers: .command), .editCommand(#selector(NSText.selectAll(_:)))),
    (KeyPress(keyCode: 0, characters: "a"), .passThrough),
    (KeyPress(keyCode: 6, characters: "z", modifiers: .command), .editCommand(Selector(("undo:")))),
    (KeyPress(keyCode: 43, characters: ",", modifiers: .command), .openSettings),
]

struct ShelfKeyMapTests {
    @Test(arguments: cardCases)
    func cards(key: KeyPress, expected: ShelfAction) {
        #expect(ShelfKeyMap.action(for: key, focus: .cards, isComposing: false, previewOpen: false) == expected)
    }

    @Test(arguments: searchCases)
    func search(key: KeyPress, expected: ShelfAction) {
        #expect(ShelfKeyMap.action(for: key, focus: .search, isComposing: false, previewOpen: false) == expected)
    }

    @Test(arguments: [KeyPress(keyCode: 36), KeyPress(keyCode: 53), KeyPress(keyCode: 49, characters: " "), KeyPress(keyCode: 48)])
    func composingGoesToTheInputMethod(key: KeyPress) {
        #expect(ShelfKeyMap.action(for: key, focus: .search, isComposing: true, previewOpen: false) == .passThrough)
    }

    @Test func escClosesPreviewFirst() {
        #expect(ShelfKeyMap.action(for: KeyPress(keyCode: 53), focus: .cards, isComposing: false, previewOpen: true) == .togglePreview)
    }

    @Test func previewKeepsArrowsAndEnter() {
        #expect(ShelfKeyMap.action(for: KeyPress(keyCode: 124), focus: .cards, isComposing: false, previewOpen: true) == .move(1))
        #expect(ShelfKeyMap.action(for: KeyPress(keyCode: 36), focus: .cards, isComposing: false, previewOpen: true) == .paste(plainText: false))
    }
}
