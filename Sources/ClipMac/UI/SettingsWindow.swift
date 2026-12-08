import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// 設定視窗。選單列的「設定…」、面板齒輪與 ⌘, 都打開它。
public final class SettingsWindowController: NSObject, NSWindowDelegate {
    private let model: SettingsModel
    private var window: NSWindow?

    /// 設定視窗開著時才需要輪詢輔助使用權限。
    private let accessibility: AccessibilityMonitor?

    public init(model: SettingsModel, accessibility: AccessibilityMonitor? = nil) {
        self.model = model
        self.accessibility = accessibility
    }

    public func show() {
        Task { await model.refresh() }
        let window = self.window ?? makeWindow()
        accessibility?.setPolling(true, for: ObjectIdentifier(self))
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
    }

    private func makeWindow() -> NSWindow {
        let hosting = NSHostingController(rootView: SettingsView(model: model, chooseApp: Self.chooseApp))
        hosting.sizingOptions = [.preferredContentSize]
        let window = NSWindow(contentViewController: hosting)
        window.styleMask = [.titled, .closable]
        window.title = localized("oh-my-clipboard Settings")
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.center()
        self.window = window
        return window
    }

    public func windowWillClose(_: Notification) {
        accessibility?.setPolling(false, for: ObjectIdentifier(self))
    }

    private static func chooseApp() -> URL? {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.application]
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.prompt = localized("Add")
        return panel.runModal() == .OK ? panel.url : nil
    }
}
