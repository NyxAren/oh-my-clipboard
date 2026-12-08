import AppKit
import Carbon.HIToolbox
import Testing
@testable import ClipMac

/// 測試不依賴這台 Mac 的鍵盤配置：一般按鍵的名稱由測試自己給。
nonisolated private func usLetters(_ keyCode: UInt32) -> String? {
    [UInt32(kVK_ANSI_V): "v", UInt32(kVK_ANSI_K): "k", UInt32(kVK_ANSI_1): "1"][keyCode]
}

struct KeyComboDisplayTests {
    @Test func modifiersFollowTheMacOrder() {
        let all = KeyCombo(keyCode: kVK_ANSI_V, modifiers: cmdKey | shiftKey | optionKey | controlKey)
        #expect(all.displayName(keyName: usLetters) == "⌃⌥⇧⌘V", "macOS 選單的順序是 ⌃⌥⇧⌘")
        #expect(KeyCombo.commandShiftV.displayName(keyName: usLetters) == "⇧⌘V")
        #expect(KeyCombo(keyCode: kVK_ANSI_1, modifiers: optionKey).displayName(keyName: usLetters) == "⌥1")
    }

    @Test func specialKeysUseSymbols() {
        let cases: [(Int, String)] = [
            (kVK_Space, "⌥Space"), (kVK_Return, "⌥↩"), (kVK_Tab, "⌥⇥"), (kVK_Delete, "⌥⌫"),
            (kVK_Escape, "⌥⎋"), (kVK_LeftArrow, "⌥←"), (kVK_UpArrow, "⌥↑"), (kVK_F5, "⌥F5"), (kVK_F19, "⌥F19"),
        ]
        for (keyCode, expected) in cases {
            #expect(KeyCombo(keyCode: keyCode, modifiers: optionKey).displayName(keyName: usLetters) == expected)
        }
    }

    @Test func unknownKeysStillShowSomething() {
        #expect(KeyCombo(keyCode: 0x7F, modifiers: cmdKey).displayName(keyName: { _ in nil }) == "⌘Key code 127")
    }
}

struct ShortcutRecordingTests {
    @Test func recordsCombosWithACommandControlOrOptionKey() {
        #expect(ShortcutRecording.interpret(keyCode: UInt16(kVK_ANSI_V), modifiers: [.command, .shift])
            == .record(.commandShiftV))
        #expect(ShortcutRecording.interpret(keyCode: UInt16(kVK_ANSI_K), modifiers: [.control, .option])
            == .record(KeyCombo(keyCode: kVK_ANSI_K, modifiers: controlKey | optionKey)))
    }

    @Test func ignoresCapsLockAndOtherFlags() {
        #expect(ShortcutRecording.interpret(keyCode: UInt16(kVK_ANSI_V), modifiers: [.command, .capsLock, .numericPad])
            == .record(KeyCombo(keyCode: kVK_ANSI_V, modifiers: cmdKey)))
    }

    /// 只按字母或只加 ⇧ 會讓那個字打不出來，不收。
    @Test func plainKeysNeedAModifier() {
        #expect(ShortcutRecording.interpret(keyCode: UInt16(kVK_ANSI_V), modifiers: []) == .needsModifier)
        #expect(ShortcutRecording.interpret(keyCode: UInt16(kVK_ANSI_V), modifiers: [.shift]) == .needsModifier)
    }

    @Test func functionKeysWorkAlone() {
        #expect(ShortcutRecording.interpret(keyCode: UInt16(kVK_F13), modifiers: [.function])
            == .record(KeyCombo(keyCode: kVK_F13, modifiers: 0)))
    }

    @Test func escapeCancels() {
        #expect(ShortcutRecording.interpret(keyCode: UInt16(kVK_Escape), modifiers: []) == .cancel)
        #expect(ShortcutRecording.interpret(keyCode: UInt16(kVK_Escape), modifiers: [.command])
            == .record(KeyCombo(keyCode: kVK_Escape, modifiers: cmdKey)), "加了修飾鍵的 esc 可以當快捷鍵")
    }

    @Test func modifierKeysAloneAreIgnored() {
        for keyCode in [kVK_Command, kVK_Shift, kVK_Option, kVK_Control, kVK_RightCommand, kVK_CapsLock, kVK_Function] {
            #expect(ShortcutRecording.interpret(keyCode: UInt16(keyCode), modifiers: [.command]) == .ignore)
        }
    }
}
