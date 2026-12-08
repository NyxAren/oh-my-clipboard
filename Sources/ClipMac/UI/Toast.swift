import AppKit
import SwiftUI

/// 一行字的短暫提示（例如「已複製」），不搶焦點，1.6 秒後淡出。
final class Toast {
    static let duration: Duration = .seconds(1.6)

    private var panel: NSPanel?
    private var dismissal: Task<Void, Never>?

    /// `anchor` 是面板原本的位置；提示顯示在它的下緣上方、水平置中。
    func show(_ message: String, near anchor: NSRect) {
        dismissal?.cancel()
        panel?.orderOut(nil)

        let host = NSHostingView(rootView: ToastView(message: message))
        let size = host.fittingSize
        let panel = NSPanel(contentRect: NSRect(x: anchor.midX - size.width / 2, y: anchor.minY + 24,
                                                width: size.width, height: size.height),
                            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.isReleasedWhenClosed = false
        panel.contentView = host
        panel.orderFrontRegardless()
        self.panel = panel

        dismissal = Task { [weak self] in
            do { try await Task.sleep(for: Self.duration) } catch { return }
            await NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.25
                panel.animator().alphaValue = 0
            }
            panel.orderOut(nil)
            if self?.panel === panel { self?.panel = nil }
        }
    }
}

private struct ToastView: View {
    let message: String

    var body: some View {
        Text(message)
            .font(.system(size: 13, weight: .medium))
            .padding(.horizontal, 18)
            .padding(.vertical, 10)
            .background { Color.clear.glassEffect(.regular, in: .capsule) }
            .padding(8)
    }
}
