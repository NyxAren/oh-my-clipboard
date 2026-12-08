import Carbon.HIToolbox

/// 一組全域快捷鍵：Carbon 虛擬鍵碼加上 Carbon 修飾鍵遮罩。
public struct KeyCombo: Equatable, Sendable {
    public let keyCode: UInt32
    public let modifiers: UInt32

    public init(keyCode: Int, modifiers: Int) {
        self.keyCode = UInt32(keyCode)
        self.modifiers = UInt32(modifiers)
    }

    public static let commandShiftV = KeyCombo(keyCode: kVK_ANSI_V, modifiers: cmdKey | shiftKey)
    /// 舊版的預設；從舊版升級、特地關掉過 ⌘⇧V 的人會沿用它。
    public static let controlOptionCommandV = KeyCombo(keyCode: kVK_ANSI_V, modifiers: controlKey | optionKey | cmdKey)
    /// 叫出面板的預設快捷鍵；使用者可以在設定裡錄別的。
    public static let defaultShelf = commandShiftV

    /// 可以出現在快捷鍵裡的 Carbon 修飾鍵。
    static let allowedModifiers = UInt32(cmdKey | shiftKey | optionKey | controlKey)

    /// 存進 UserDefaults 的樣子。
    var dictionary: [String: Int] { ["keyCode": Int(keyCode), "modifiers": Int(modifiers)] }

    /// 讀不懂、或鍵碼與修飾鍵超出範圍時回傳 nil（設定檔可能被手動改壞）。
    init?(dictionary: [String: Any]) {
        guard let keyCode = dictionary["keyCode"] as? Int, let modifiers = dictionary["modifiers"] as? Int,
              (0..<128).contains(keyCode), modifiers >= 0,
              UInt32(exactly: modifiers).map({ $0 & ~Self.allowedModifiers == 0 }) ?? false else { return nil }
        self.init(keyCode: keyCode, modifiers: modifiers)
    }
}

public enum HotKeyError: Error, Equatable {
    case handlerInstallFailed(OSStatus)
    /// 同一個 process 重複註冊同一組按鍵時是 eventHotKeyExistsErr（-9878）。
    /// 注意：別的 app 也註冊了同一組按鍵時，這裡照樣會成功，偵測不到。
    case registrationFailed(OSStatus)
}

/// 用 Carbon `RegisterEventHotKey` 註冊全域快捷鍵，不需要「輸入監控」權限。
public final class HotKey {
    private static let signature: OSType = 0x4F4D_4342 // 'OMCB'
    private static var nextID: UInt32 = 1
    private static var actions: [UInt32: () -> Void] = [:]
    private static var handlerRef: EventHandlerRef?

    private let id: UInt32
    private var hotKeyRef: EventHotKeyRef?

    public init(combo: KeyCombo, onPress: @escaping () -> Void) throws(HotKeyError) {
        try Self.installHandlerIfNeeded()
        id = Self.nextID
        Self.nextID += 1
        var ref: EventHotKeyRef?
        let status = RegisterEventHotKey(
            combo.keyCode, combo.modifiers,
            EventHotKeyID(signature: Self.signature, id: id),
            GetApplicationEventTarget(), OptionBits(kEventHotKeyExclusive), &ref
        )
        guard status == noErr, let ref else { throw .registrationFailed(status) }
        hotKeyRef = ref
        Self.actions[id] = onPress
    }

    public func unregister() {
        guard let ref = hotKeyRef else { return }
        UnregisterEventHotKey(ref)
        hotKeyRef = nil
        Self.actions[id] = nil
    }

    private static func installHandlerIfNeeded() throws(HotKeyError) {
        guard handlerRef == nil else { return }
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let status = InstallEventHandler(GetApplicationEventTarget(), hotKeyEventHandler, 1, &spec, nil, &handlerRef)
        guard status == noErr else { throw .handlerInstallFailed(status) }
    }

    fileprivate static func dispatch(id: UInt32) {
        actions[id]?()
    }
}

/// Carbon 會在主執行緒呼叫這個 C callback。
private nonisolated func hotKeyEventHandler(
    _: EventHandlerCallRef?, _ event: EventRef?, _: UnsafeMutableRawPointer?
) -> OSStatus {
    guard let event else { return OSStatus(eventNotHandledErr) }
    var hotKeyID = EventHotKeyID()
    let status = GetEventParameter(
        event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
        nil, MemoryLayout<EventHotKeyID>.size, nil, &hotKeyID
    )
    guard status == noErr else { return status }
    MainActor.assumeIsolated { HotKey.dispatch(id: hotKeyID.id) }
    return noErr
}
