import Carbon.HIToolbox
import Testing
@testable import ClipMac

// 用一組沒人會用的按鍵（⌃⌥⌘F19），避免跟機器上其他 app 的熱鍵衝突。
private let unusedCombo = KeyCombo(keyCode: kVK_F19, modifiers: controlKey | optionKey | cmdKey)

@Suite(.serialized)
struct HotKeyTests {
    @Test func registersAndUnregisters() throws {
        let hotKey = try HotKey(combo: unusedCombo) {}
        hotKey.unregister()
    }

    @Test func secondRegistrationInSameProcessFails() throws {
        let first = try HotKey(combo: unusedCombo) {}
        defer { first.unregister() }

        #expect {
            _ = try HotKey(combo: unusedCombo) {}
        } throws: { error in
            (error as? HotKeyError) == .registrationFailed(OSStatus(eventHotKeyExistsErr))
        }
    }

    @Test func comboCanBeRegisteredAgainAfterUnregister() throws {
        try HotKey(combo: unusedCombo) {}.unregister()
        try HotKey(combo: unusedCombo) {}.unregister()
    }

    @Test func commandShiftVUsesCarbonValues() {
        #expect(KeyCombo.commandShiftV.keyCode == 9)
        #expect(KeyCombo.commandShiftV.modifiers == UInt32(cmdKey | shiftKey))
    }

    @Test func shelfHotKeyDefaultsToCommandShiftV() {
        #expect(KeyCombo.defaultShelf == .commandShiftV)
    }
}
