import AppKit
import ClipCore

/// 要把內容貼進去的 app。用 pid 而不是 NSRunningApplication，測試時才能自己造。
public struct PasteTarget: Equatable, Sendable {
    public let pid: pid_t
    public let name: String

    public init(pid: pid_t, name: String) {
        self.pid = pid
        self.name = name
    }
}

public enum PasteOutcome: Equatable, Sendable {
    case pasted
    /// 內容已經在剪貼簿上，但沒有送出 ⌘V，使用者需要自己貼上。
    case copiedOnly(CopiedOnlyReason)
}

public enum CopiedOnlyReason: Equatable, Sendable {
    case notTrusted
    case targetGone
    case targetNotFrontmost
}

/// Paster 需要的系統操作。正式環境用 `LivePasteSystem`，測試用假的。
public protocol PasteSystem {
    var isAccessibilityTrusted: Bool { get }
    var heldModifiers: CGEventFlags { get }
    func isRunning(_ pid: pid_t) -> Bool
    func isFrontmost(_ pid: pid_t) -> Bool
    func activate(_ pid: pid_t)
    func post(_ events: [CGEvent])
}

public struct LivePasteSystem: PasteSystem {
    public init() {}

    public var isAccessibilityTrusted: Bool { AXIsProcessTrusted() }
    public var heldModifiers: CGEventFlags { CGEventSource.flagsState(.combinedSessionState) }

    public func isRunning(_ pid: pid_t) -> Bool {
        NSRunningApplication(processIdentifier: pid).map { !$0.isTerminated } ?? false
    }

    public func isFrontmost(_ pid: pid_t) -> Bool {
        NSWorkspace.shared.frontmostApplication?.processIdentifier == pid
    }

    public func activate(_ pid: pid_t) {
        NSRunningApplication(processIdentifier: pid)?.activate()
    }

    public func post(_ events: [CGEvent]) {
        for event in events { event.post(tap: .cghidEventTap) }
    }
}

/// 把內容寫進剪貼簿，切回目標 app，送出 ⌘V。
public final class Paster {
    private static let modifierMask: CGEventFlags = [.maskCommand, .maskShift, .maskAlternate, .maskControl]

    public private(set) var lastSelfWriteChangeCount: Int?

    private let pasteboard: NSPasteboard
    private let system: PasteSystem
    private let activationTimeout: Duration
    private let modifierReleaseTimeout: Duration
    private let pollInterval: Duration

    public init(
        pasteboard: NSPasteboard = .general,
        system: PasteSystem = LivePasteSystem(),
        activationTimeout: Duration = .milliseconds(500),
        modifierReleaseTimeout: Duration = .seconds(1),
        pollInterval: Duration = .milliseconds(10)
    ) {
        self.pasteboard = pasteboard
        self.system = system
        self.activationTimeout = activationTimeout
        self.modifierReleaseTimeout = modifierReleaseTimeout
        self.pollInterval = pollInterval
    }

    /// 只寫進剪貼簿，不切 app、不送按鍵（⌘C 複製這一筆）。
    public func copy(_ representations: [Representation], plainTextOnly: Bool = false) {
        lastSelfWriteChangeCount = PasteboardCodec.write(representations, to: pasteboard, plainTextOnly: plainTextOnly)
    }

    public func paste(_ representations: [Representation], plainTextOnly: Bool = false, into target: PasteTarget) async -> PasteOutcome {
        copy(representations, plainTextOnly: plainTextOnly)
        guard system.isAccessibilityTrusted else { return .copiedOnly(.notTrusted) }
        guard system.isRunning(target.pid) else { return .copiedOnly(.targetGone) }
        if !system.isFrontmost(target.pid) {
            system.activate(target.pid)
            let cameBack = await poll(timeout: activationTimeout) { self.system.isFrontmost(target.pid) }
            guard cameBack else { return .copiedOnly(.targetNotFrontmost) }
        }
        // 按快捷鍵叫出面板的瞬間，使用者手指可能還在修飾鍵上；等全部放開再送，避免目標 app 收到多餘的修飾鍵。
        // 等超過時限照樣送出，因為事件本身的 flags 只有 ⌘。
        _ = await poll(timeout: modifierReleaseTimeout) {
            self.system.heldModifiers.isDisjoint(with: Self.modifierMask)
        }
        // 等待期間使用者可能切走（例如 ⌘⇧Tab）或目標 app 結束了，送出前再確認一次。
        guard system.isRunning(target.pid) else { return .copiedOnly(.targetGone) }
        guard system.isFrontmost(target.pid) else { return .copiedOnly(.targetNotFrontmost) }
        system.post(KeyEvents.commandV())
        return .pasted
    }

    private func poll(timeout: Duration, until condition: () -> Bool) async -> Bool {
        let clock = ContinuousClock()
        let deadline = clock.now + timeout
        while !condition() {
            guard clock.now < deadline else { return false }
            try? await Task.sleep(for: pollInterval)
        }
        return true
    }
}
