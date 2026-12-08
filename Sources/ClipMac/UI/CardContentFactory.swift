import AppKit
import ClipCore
import SwiftUI
import UniformTypeIdentifiers

/// 卡片出現時才從資料庫讀的額外資料：清單只載入 ClipItem（不含原始內容）。
struct CardExtras: Equatable {
    var fileURLs: [URL] = []
    var richText: AttributedString?
}

/// ClipItem → 卡片要畫的內容。
enum CardContentFactory {
    static var unknownAppName: String { localized("Unknown app") }

    static func make(_ item: ClipItem, extras: CardExtras?, appearance: AppAppearance) -> CardContent {
        let (body, detail) = bodyAndDetail(of: item, extras: extras)
        return CardContent(
            id: item.id,
            kind: item.kind,
            appName: item.sourceAppName ?? unknownAppName,
            appIcon: appearance.icon(for: item.sourceBundleID),
            tint: appearance.tint(for: item.sourceBundleID),
            body: body,
            date: item.lastCopiedAt,
            detail: detail
        )
    }

    private static func bodyAndDetail(of item: ClipItem, extras: CardExtras?) -> (CardContent.Body, String?) {
        switch item.kind {
        case .text:
            return (.text(item.title), CardFormatting.characterCount(item.textLength))
        case .rich:
            let body: CardContent.Body = extras?.richText.map { .rich($0) } ?? .text(item.title)
            return (body, CardFormatting.characterCount(item.textLength))
        case .link:
            return (.link(host: URL(string: item.title)?.host() ?? item.title, url: item.title), nil)
        case .image:
            let detail = item.title.firstMatch(of: /^\d+×\d+/).map { String($0.0) }
            return (.image(item.thumbnail.flatMap(NSImage.init(data:))), detail)
        case .file:
            return files(of: item, urls: extras?.fileURLs ?? [])
        }
    }

    private static func files(of item: ClipItem, urls: [URL]) -> (CardContent.Body, String?) {
        guard !urls.isEmpty else {
            // 還沒載入路徑：先用標題和副檔名的圖示。
            let type = UTType(filenameExtension: (item.title as NSString).pathExtension) ?? .data
            return (.files([.init(name: item.title, icon: NSWorkspace.shared.icon(for: type))]), nil)
        }
        let entries = urls.map { CardContent.FileEntry(name: $0.lastPathComponent, icon: NSWorkspace.shared.icon(forFile: $0.path)) }
        if urls.count > 1 { return (.files(entries), localized("\(urls.count) files")) }
        let size = (try? urls[0].resourceValues(forKeys: [.fileSizeKey]))?.fileSize
        return (.files(entries), size.map(CardFormatting.byteCount))
    }

    /// 卡片上的格式文字預覽：拿掉前景色與背景色（淺色 RTF 在深色卡片上會看不見，反之亦然），
    /// 字級夾在 11–17 pt 之間、保留粗斜體，只取前 `maxLength` 個字。
    static func richPreview(fromRTF data: Data, maxLength: Int = 1_000) -> AttributedString? {
        guard let full = try? NSAttributedString(data: data, options: [.documentType: NSAttributedString.DocumentType.rtf],
                                                 documentAttributes: nil),
              full.length > 0
        else { return nil }
        let prefix = String(full.string.prefix(maxLength))
        let text = NSMutableAttributedString(attributedString: full.attributedSubstring(from: NSRange(location: 0, length: (prefix as NSString).length)))
        let whole = NSRange(location: 0, length: text.length)
        text.removeAttribute(.foregroundColor, range: whole)
        text.removeAttribute(.backgroundColor, range: whole)
        text.enumerateAttribute(.font, in: whole) { value, range, _ in
            let font = value as? NSFont ?? .systemFont(ofSize: 13)
            let size = min(max(font.pointSize, 11), 17)
            if size != font.pointSize, let resized = NSFont(descriptor: font.fontDescriptor, size: size) {
                text.addAttribute(.font, value: resized, range: range)
            }
        }
        return try? AttributedString(text, including: \.appKit)
    }
}
