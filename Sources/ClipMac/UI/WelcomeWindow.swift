import AppKit
import SwiftUI

/// 第一次啟動的歡迎視窗。權限狀態跟著 `AccessibilityMonitor` 即時更新；
/// 按「開始使用」或直接關掉視窗都算看過了。
public final class WelcomeWindowController: NSObject, NSWindowDelegate {
    private let monitor: AccessibilityMonitor
    private let hotKeyName: () -> String
    private let openAccessibilitySettings: () -> Void
    private let onDismiss: () -> Void
    private var window: NSWindow?

    /// 視窗關掉時呼叫（含按「開始使用」）。
    public var onClose: (() -> Void)?

    public init(monitor: AccessibilityMonitor,
                hotKeyName: @escaping () -> String,
                openAccessibilitySettings: @escaping () -> Void,
                onDismiss: @escaping () -> Void) {
        self.monitor = monitor
        self.hotKeyName = hotKeyName
        self.openAccessibilitySettings = openAccessibilitySettings
        self.onDismiss = onDismiss
    }

    public func show() {
        let window = self.window ?? makeWindow()
        monitor.setPolling(true, for: ObjectIdentifier(self))
        NSApp.activate()
        // 協同啟用可能被拒絕（選單列 app），視窗會留在別的 app 後面。
        window.orderFrontRegardless()
        window.makeKeyAndOrderFront(nil)
    }

    private func makeWindow() -> NSWindow {
        let hosting = NSHostingController(rootView: WelcomeContent(
            monitor: monitor,
            hotKeyName: hotKeyName(),
            openAccessibilitySettings: openAccessibilitySettings,
            done: { [weak self] in self?.window?.close() }))
        hosting.sizingOptions = [.preferredContentSize]
        let window = NSWindow(contentViewController: hosting)
        window.styleMask = [.titled, .closable]
        window.title = ""
        // 使用者會切到系統設定去授權，浮在上面才看得到狀態打勾；選單列 app 也常常啟用不了。
        window.level = .floating
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.center()
        self.window = window
        return window
    }

    public func windowWillClose(_: Notification) {
        monitor.setPolling(false, for: ObjectIdentifier(self))
        onDismiss()
        onClose?()
    }
}

/// 讀 monitor 的 `isTrusted`，讓 WelcomeView 隨權限即時更新。
private struct WelcomeContent: View {
    let monitor: AccessibilityMonitor
    let hotKeyName: String
    let openAccessibilitySettings: () -> Void
    let done: () -> Void

    var body: some View {
        WelcomeView(icon: NSApp.applicationIconImage,
                    hotKeyName: hotKeyName,
                    isTrusted: monitor.isTrusted,
                    openAccessibilitySettings: openAccessibilitySettings,
                    done: done)
    }
}
