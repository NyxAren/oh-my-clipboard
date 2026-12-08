import AppKit

/// 一次按鍵，只留判斷需要的部分；測試可以自己造。
nonisolated struct KeyPress: Equatable, Sendable {
    static let relevantModifiers: NSEvent.ModifierFlags = [.command, .shift, .option, .control]

    let keyCode: UInt16
    /// `NSEvent.characters`（受 ⇧、⌥ 影響）。
    let characters: String
    let modifiers: NSEvent.ModifierFlags

    init(keyCode: UInt16, characters: String = "", modifiers: NSEvent.ModifierFlags = []) {
        self.keyCode = keyCode
        self.characters = characters
        self.modifiers = modifiers.intersection(Self.relevantModifiers)
    }

    init(_ event: NSEvent) {
        self.init(keyCode: event.keyCode, characters: event.characters ?? "", modifiers: event.modifierFlags)
    }
}

nonisolated enum ShelfAction: Equatable, Sendable {
    case move(Int), first, last
    case paste(plainText: Bool)
    /// 0 起算。
    case pasteIndex(Int, plainText: Bool)
    case copy, delete, togglePreview
    /// 卡片列的 ⌘Z：復原上一次刪除。
    case undo
    /// ⌘,：打開設定視窗。
    case openSettings
    /// Tab、⌘F：切到搜尋框，不輸入字。
    case focusSearch
    /// 卡片列上打一般字：切到搜尋框，同一個事件再交給搜尋框（輸入法也收得到第一個鍵）。
    case startTyping
    case focusCards, close
    /// 搜尋框的 ⌘C/⌘V/⌘X/⌘A/⌘Z：面板沒有 Edit 選單，要自己送給 field editor。
    case editCommand(Selector)
    /// 交給目前的 first responder。
    case passThrough
    /// 吃掉、不做事，避免卡片列上按到沒定義的鍵時嗶一聲。
    case ignore
}

/// 依焦點在搜尋欄或卡片上，決定按鍵的行為。
enum ShelfKeyMap {
    private enum Key {
        static let left: UInt16 = 123, right: UInt16 = 124, down: UInt16 = 125, up: UInt16 = 126
        static let returnKey: UInt16 = 36, enter: UInt16 = 76, tab: UInt16 = 48, escape: UInt16 = 53
        static let space: UInt16 = 49, delete: UInt16 = 51, forwardDelete: UInt16 = 117
        /// 數字列 1–9 的 keyCode。按著 ⇧ 時 characters 會變成符號，所以用 keyCode 判斷。
        static let digits: [UInt16] = [18, 19, 20, 21, 23, 22, 26, 28, 25]
    }

    private static let editCommands: [String: Selector] = [
        "c": #selector(NSText.copy(_:)),
        "v": #selector(NSText.paste(_:)),
        "x": #selector(NSText.cut(_:)),
        "a": #selector(NSText.selectAll(_:)),
        "z": Selector(("undo:")),
    ]

    static func action(for key: KeyPress, focus: ShelfFocus, isComposing: Bool, previewOpen: Bool) -> ShelfAction {
        // 輸入法組字中：Enter 是選字、Esc 是取消組字，全部交給輸入法。
        if focus == .search && isComposing { return .passThrough }

        let mods = key.modifiers
        let plainText = mods.contains(.shift)
        if key.keyCode == Key.escape { return previewOpen ? .togglePreview : .close }
        if mods.contains(.command), mods.isDisjoint(with: [.option, .control]),
           let index = Key.digits.firstIndex(of: key.keyCode) {
            return .pasteIndex(index, plainText: plainText)
        }
        if key.keyCode == Key.returnKey || key.keyCode == Key.enter, mods.isSubset(of: .shift) {
            return .paste(plainText: plainText)
        }
        if key.keyCode == Key.tab, mods.isEmpty { return focus == .cards ? .focusSearch : .focusCards }
        if mods == .command, key.characters == "," { return .openSettings }

        return focus == .cards ? cardAction(for: key) : searchAction(for: key)
    }

    private static func cardAction(for key: KeyPress) -> ShelfAction {
        let mods = key.modifiers
        if mods == .command {
            switch key.keyCode {
            case Key.up: return .first
            case Key.down: return .last
            default: break
            }
            switch key.characters.lowercased() {
            case "f": return .focusSearch
            case "c": return .copy
            case "z": return .undo
            default: return .ignore
            }
        }
        if mods.isEmpty {
            switch key.keyCode {
            case Key.left: return .move(-1)
            case Key.right: return .move(1)
            case Key.delete, Key.forwardDelete: return .delete
            case Key.space: return .togglePreview
            default: break
            }
        }
        // 一般可列印字元（⌥ 可以，⌘、⌃ 不行）就開始搜尋。
        if mods.isDisjoint(with: [.command, .control]), isPrintable(key.characters) { return .startTyping }
        return .ignore
    }

    private static func searchAction(for key: KeyPress) -> ShelfAction {
        let mods = key.modifiers
        guard mods.contains(.command) else { return .passThrough }
        let letter = key.characters.lowercased()
        if mods == [.command, .shift], letter == "z" { return .editCommand(Selector(("redo:"))) }
        if mods == .command, let command = editCommands[letter] { return .editCommand(command) }
        // ⌘← ⌘→ 之類的游標移動交給搜尋框，其他 ⌘ 組合鍵吃掉。
        return [Key.left, Key.right, Key.up, Key.down, Key.delete].contains(key.keyCode) ? .passThrough : .ignore
    }

    /// 方向鍵、F 鍵的 characters 落在 Unicode 私用區（U+F700 起），控制字元也不算。
    private static func isPrintable(_ characters: String) -> Bool {
        guard !characters.isEmpty else { return false }
        return characters.unicodeScalars.allSatisfy { scalar in
            !scalar.properties.generalCategory.isControlOrPrivateUse
        }
    }
}

private extension Unicode.GeneralCategory {
    var isControlOrPrivateUse: Bool {
        self == .control || self == .privateUse || self == .format || self == .unassigned
    }
}
