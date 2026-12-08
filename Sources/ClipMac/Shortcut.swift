import AppKit
import Carbon.HIToolbox

extension KeyCombo {
    /// 設定與選單裡顯示的樣子，例如 `⇧⌘V`。修飾鍵照 macOS 選單的順序 ⌃⌥⇧⌘；
    /// 一般按鍵照目前的鍵盤配置（用輸入法時取英文配置），所以 Dvorak 的使用者看到的是自己按的那個字。
    public var displayName: String { displayName(keyName: Self.layoutKeyName) }

    func displayName(keyName: (UInt32) -> String?) -> String {
        let symbols: [(Int, String)] = [(controlKey, "⌃"), (optionKey, "⌥"), (shiftKey, "⇧"), (cmdKey, "⌘")]
        let prefix = symbols.filter { modifiers & UInt32($0.0) != 0 }.map(\.1).joined()
        let key = Self.specialKeyNames[Int(keyCode)] ?? keyName(keyCode)?.uppercased() ?? localized("Key code \(Int(keyCode))")
        return prefix + key
    }

    static let functionKeys: [Int] = [
        kVK_F1, kVK_F2, kVK_F3, kVK_F4, kVK_F5, kVK_F6, kVK_F7, kVK_F8, kVK_F9, kVK_F10,
        kVK_F11, kVK_F12, kVK_F13, kVK_F14, kVK_F15, kVK_F16, kVK_F17, kVK_F18, kVK_F19, kVK_F20,
    ]

    private static let specialKeyNames: [Int: String] = {
        var names: [Int: String] = [
            kVK_Space: localized("Space"), kVK_Return: "↩", kVK_ANSI_KeypadEnter: "⌤", kVK_Tab: "⇥",
            kVK_Delete: "⌫", kVK_ForwardDelete: "⌦", kVK_Escape: "⎋",
            kVK_LeftArrow: "←", kVK_RightArrow: "→", kVK_UpArrow: "↑", kVK_DownArrow: "↓",
            kVK_Home: "↖", kVK_End: "↘", kVK_PageUp: "⇞", kVK_PageDown: "⇟",
        ]
        for (index, keyCode) in functionKeys.enumerated() { names[keyCode] = "F\(index + 1)" }
        return names
    }()

    /// 用目前的英文鍵盤配置把鍵碼翻成字。
    static func layoutKeyName(_ keyCode: UInt32) -> String? {
        guard let source = TISCopyCurrentASCIICapableKeyboardLayoutInputSource()?.takeRetainedValue(),
              let raw = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData) else { return nil }
        let layoutData = Unmanaged<CFData>.fromOpaque(raw).takeUnretainedValue() as Data
        return layoutData.withUnsafeBytes { buffer -> String? in
            guard let layout = buffer.bindMemory(to: UCKeyboardLayout.self).baseAddress else { return nil }
            var deadKeyState: UInt32 = 0
            var characters = [UniChar](repeating: 0, count: 4)
            var length = 0
            let status = UCKeyTranslate(
                layout, UInt16(keyCode), UInt16(kUCKeyActionDisplay), 0, UInt32(LMGetKbdType()),
                OptionBits(kUCKeyTranslateNoDeadKeysBit), &deadKeyState, characters.count, &length, &characters)
            guard status == noErr, length > 0 else { return nil }
            let text = String(utf16CodeUnits: characters, count: length).trimmingCharacters(in: .whitespacesAndNewlines)
            return text.isEmpty ? nil : text
        }
    }
}

/// 設定裡錄快捷鍵時，怎麼看待使用者按下的鍵。
public enum ShortcutRecording {
    public enum Outcome: Equatable, Sendable {
        case record(KeyCombo)
        /// esc：不改，結束錄製。
        case cancel
        /// 只按字母（或只加 ⇧）會讓那個字打不出來，要加上 ⌘、⌃ 或 ⌥；F1–F20 可以單獨用。
        case needsModifier
        /// 單獨按修飾鍵，繼續等。
        case ignore
    }

    private static let modifierKeys: Set<Int> = [
        kVK_Command, kVK_RightCommand, kVK_Shift, kVK_RightShift, kVK_Option, kVK_RightOption,
        kVK_Control, kVK_RightControl, kVK_CapsLock, kVK_Function,
    ]

    public static func interpret(keyCode: UInt16, modifiers: NSEvent.ModifierFlags) -> Outcome {
        if modifierKeys.contains(Int(keyCode)) { return .ignore }
        let flags = modifiers.intersection([.command, .control, .option, .shift])
        if keyCode == UInt16(kVK_Escape), flags.isEmpty { return .cancel }
        if flags.isDisjoint(with: [.command, .control, .option]), !KeyCombo.functionKeys.contains(Int(keyCode)) {
            return .needsModifier
        }
        let carbon: [(NSEvent.ModifierFlags, Int)] = [(.command, cmdKey), (.shift, shiftKey), (.option, optionKey), (.control, controlKey)]
        let mask = carbon.reduce(0) { flags.contains($1.0) ? $0 | $1.1 : $0 }
        return .record(KeyCombo(keyCode: Int(keyCode), modifiers: mask))
    }
}
