import Carbon.HIToolbox
import CoreGraphics

public enum KeyEvents {
    /// ⌘V 的按下與放開事件。flags 明確設成只有 ⌘，不會帶到使用者手上還按著的 ⇧。
    public static func commandV() -> [CGEvent] {
        let source = CGEventSource(stateID: .combinedSessionState)
        let key = CGKeyCode(kVK_ANSI_V)
        let events = [true, false].compactMap {
            CGEvent(keyboardEventSource: source, virtualKey: key, keyDown: $0)
        }
        for event in events { event.flags = .maskCommand }
        return events
    }
}
