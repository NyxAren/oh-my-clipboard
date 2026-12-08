import AppKit
import Quartz
import SwiftUI

/// Space 預覽：面板的子視窗，不會變成 key，鍵盤焦點一直留在面板。
/// 不用系統的 QLPreviewPanel，只有檔案才嵌入 QLPreviewView。
final class PreviewWindow: NSPanel {
    static let maxSize = NSSize(width: 720, height: 480)
    static let textSize = NSSize(width: 600, height: 400)
    private static let gap: CGFloat = 12

    private let glass = NSGlassEffectView()
    private var quickLook: QLPreviewView?

    init() {
        super.init(contentRect: NSRect(origin: .zero, size: Self.textSize),
                   styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        level = .statusBar
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        animationBehavior = .none
        glass.cornerRadius = 22
        contentView = glass
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    /// 顯示在 `parent` 上方、水平置中，不超出它所在的螢幕。
    func show(_ content: PreviewContent, above parent: NSWindow) {
        let (view, size) = makeView(for: content)
        glass.contentView = view

        let anchor = parent.frame
        let screen = (parent.screen ?? NSScreen.main)?.visibleFrame ?? anchor
        var frame = NSRect(x: anchor.midX - size.width / 2, y: anchor.maxY + Self.gap, width: size.width, height: size.height)
        frame.origin.x = min(max(frame.minX, screen.minX), screen.maxX - frame.width)
        frame.origin.y = min(frame.minY, screen.maxY - frame.height)
        setFrame(frame, display: true)

        if parent.childWindows?.contains(self) != true { parent.addChildWindow(self, ordered: .above) }
        orderFront(nil)
    }

    func dismiss() {
        parent?.removeChildWindow(self)
        orderOut(nil)
        closeQuickLook()
        glass.contentView = nil
    }

    private func closeQuickLook() {
        quickLook?.close()
        quickLook = nil
    }

    private func makeView(for content: PreviewContent) -> (NSView, NSSize) {
        closeQuickLook()
        switch content {
        case .text(let text):
            let string = NSAttributedString(string: text, attributes: [
                .font: NSFont.systemFont(ofSize: 13), .foregroundColor: NSColor.labelColor,
            ])
            return (textView(showing: string, adaptiveColors: false), Self.textSize)
        case .rich(let data, let uti):
            guard let string = Self.attributedString(from: data, uti: uti) else { return message(localized("Can’t display this rich text")) }
            return (textView(showing: string, adaptiveColors: true), Self.textSize)
        case .image(let data):
            guard let image = NSImage(data: data) else { return message(localized("Can’t display this image")) }
            let imageView = NSImageView(image: image)
            imageView.imageScaling = .scaleProportionallyUpOrDown
            return (padded(imageView, by: 10), Self.fittedSize(for: image.size))
        case .files(let urls):
            let url = urls[0]
            guard FileManager.default.fileExists(atPath: url.path) else {
                return message(url.lastPathComponent, detail: localized("The file has been moved or deleted"))
            }
            let preview = QLPreviewView(frame: NSRect(origin: .zero, size: Self.maxSize), style: .normal)!
            preview.previewItem = url as NSURL
            quickLook = preview
            return (padded(preview, by: 10), Self.maxSize)
        case .unavailable:
            return message(localized("Nothing to preview"))
        }
    }

    /// 等比縮進 720×480，太小的圖至少給 240 寬，視窗才不會小到看不見。
    static func fittedSize(for imageSize: NSSize) -> NSSize {
        guard imageSize.width > 0, imageSize.height > 0 else { return textSize }
        let scale = min(maxSize.width / imageSize.width, maxSize.height / imageSize.height, 1)
        return NSSize(width: max(imageSize.width * scale, 240), height: max(imageSize.height * scale, 160))
    }

    private static func attributedString(from data: Data, uti: String) -> NSAttributedString? {
        let type: NSAttributedString.DocumentType = switch uti {
        case "com.apple.flat-rtfd": .rtfd
        case "public.html": .html
        default: .rtf
        }
        return try? NSAttributedString(data: data, options: [.documentType: type], documentAttributes: nil)
    }

    private func textView(showing string: NSAttributedString, adaptiveColors: Bool) -> NSView {
        let scrollView = NSTextView.scrollableTextView()
        scrollView.drawsBackground = false
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = true
        let textView = scrollView.documentView as! NSTextView
        textView.isEditable = false
        textView.isSelectable = false
        textView.drawsBackground = false
        textView.textContainerInset = NSSize(width: 14, height: 14)
        // 富文字原本的黑字在深色模式下改成看得見的顏色。
        textView.usesAdaptiveColorMappingForDarkAppearance = adaptiveColors
        textView.textStorage?.setAttributedString(string)
        return scrollView
    }

    private func message(_ title: String, detail: String? = nil) -> (NSView, NSSize) {
        let view = NSHostingView(rootView: PreviewMessage(title: title, detail: detail))
        return (view, NSSize(width: 360, height: 160))
    }

    private func padded(_ view: NSView, by inset: CGFloat) -> NSView {
        let container = NSView()
        view.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(view)
        NSLayoutConstraint.activate([
            view.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: inset),
            view.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -inset),
            view.topAnchor.constraint(equalTo: container.topAnchor, constant: inset),
            view.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -inset),
        ])
        return container
    }
}

private struct PreviewMessage: View {
    let title: String
    let detail: String?

    var body: some View {
        VStack(spacing: 6) {
            Text(title).font(.system(size: 14, weight: .semibold)).lineLimit(2).truncationMode(.middle)
            if let detail { Text(detail).font(.system(size: 12)).foregroundStyle(.secondary) }
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
