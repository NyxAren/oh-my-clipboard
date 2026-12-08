import CryptoKit
import Foundation
import UniformTypeIdentifiers

public enum ClipBuildError: Error, Equatable, Sendable {
    /// 剪貼簿上一個讀得到的類型都沒有。
    case empty
    /// 只有我們不認得的類型（例如某個 app 的私有格式）。
    case unsupported
    /// 剪貼簿被清空：只有空字串或全是 NUL 的純文字（瀏覽器擴充功能清除密碼時就是這樣）。
    case cleared
    /// 超過單筆大小上限（一般 50 MB、圖片 200 MB），丟棄。
    case tooLarge(byteSize: Int)
}

/// 把剪貼簿讀到的所有表示整理成一筆 `NewClip`：判斷種類、算 checksum、產生標題與 search_text。
public struct ClipBuilder: Sendable {
    public static let plainTextUTF8 = "public.utf8-plain-text"
    public static let plainTextUTF16 = "public.utf16-plain-text"
    public static let fileURL = "public.file-url"
    /// 判斷 rich 的格式類型，也是算 checksum 時挑選的優先順序。
    public static let richTypes = ["public.rtf", "com.apple.flat-rtfd", "public.html"]
    static let maxTitleLength = 200

    public let maxTotalBytes: Int
    /// 圖片另有較高的上限：Preview 複製 24 MP 照片光 TIFF 就約 96 MB。
    public let maxImageBytes: Int
    /// 縮圖以像素數為上限，不看檔案大小：未壓縮的 TIFF 很大但解碼便宜，
    /// 超大像素的圖片才會讓縮圖慢到卡住寫入佇列。
    public let maxThumbnailPixels: Int

    public init(
        maxTotalBytes: Int = 50 * 1024 * 1024,
        maxImageBytes: Int = 200 * 1024 * 1024,
        maxThumbnailPixels: Int = 100_000_000
    ) {
        self.maxTotalBytes = maxTotalBytes
        self.maxImageBytes = maxImageBytes
        self.maxThumbnailPixels = maxThumbnailPixels
    }

    public func build(_ representations: [Representation], source: ClipSource?, copiedAt: Date) throws(ClipBuildError) -> NewClip {
        guard !representations.isEmpty else { throw .empty }
        if Self.isCleared(representations) { throw .cleared }
        var representations = representations
        if Self.byteSize(of: representations) > maxTotalBytes {
            representations = Self.keepingSmallestImageOfEachItem(representations)
        }
        guard let content = classify(representations) else { throw .unsupported }
        let byteSize = Self.byteSize(of: representations)
        let limit = content.kind == .image ? max(maxTotalBytes, maxImageBytes) : maxTotalBytes
        guard byteSize <= limit else { throw .tooLarge(byteSize: byteSize) }
        return NewClip(
            kind: content.kind,
            checksum: Self.checksum(kind: content.kind, parts: content.identity),
            title: content.title,
            searchText: content.searchText,
            sourceBundleID: source?.bundleID,
            sourceAppName: source?.appName,
            copiedAt: copiedAt,
            representations: representations,
            thumbnail: content.thumbnail
        )
    }

    /// 純文字是空的或全是 NUL，而且沒有檔案、網址、rich、圖片：Safari 寫 ""、Chrome 寫 "\u{0}"。
    /// `org.chromium.*` 之類瀏覽器附帶的類型不影響判斷。
    public static func isCleared(_ representations: [Representation]) -> Bool {
        guard let text = plainText(in: representations), text.allSatisfy({ $0 == "\u{0}" }) else { return false }
        return !representations.contains { rep in
            rep.uti == fileURL || rep.uti == "public.url" || richTypes.contains(rep.uti)
                || UTType(rep.uti)?.conforms(to: .image) == true
        }
    }

    private static func byteSize(of representations: [Representation]) -> Int {
        representations.reduce(0) { $0 + $1.data.count }
    }

    /// 同一個 item 的多種圖片格式是同一張圖時（像素尺寸都一樣），超過上限就只留最小的那個
    /// （例如 Preview 同時給 TIFF 和 PNG 時留 PNG）。尺寸不同（全尺寸加小預覽圖）或讀不出尺寸就全部保留，
    /// 不能為了省空間只存下小圖。
    private static func keepingSmallestImageOfEachItem(_ representations: [Representation]) -> [Representation] {
        let isImage = { (rep: Representation) in UTType(rep.uti)?.conforms(to: .image) == true }
        let images = representations.indices.filter { isImage(representations[$0]) }
        var drop = Set<Int>()
        for group in Dictionary(grouping: images, by: { representations[$0].pbIndex }).values where group.count > 1 {
            let sizes = group.map { ImageTools.pixelSize(of: representations[$0].data) }
            guard let first = sizes[0], sizes.allSatisfy({ $0 == first }),
                  let smallest = group.min(by: { representations[$0].data.count < representations[$1].data.count })
            else { continue }
            drop.formUnion(group.filter { $0 != smallest })
        }
        return representations.indices.filter { !drop.contains($0) }.map { representations[$0] }
    }

    private struct Content {
        let kind: ClipKind
        let identity: [Data]
        let title: String
        let searchText: String
        var thumbnail: Data? = nil
    }

    /// 優先順序：檔案 → 文字（連結、rich、純文字）→ 圖片。文字排在圖片前面，
    /// 因為 Excel、Numbers 複製儲存格時會附一張 PNG，但使用者要的是文字。
    private func classify(_ representations: [Representation]) -> Content? {
        if let files = files(in: representations) { return files }
        let first = representations.filter { $0.pbIndex == representations[0].pbIndex }
        if let text = Self.plainText(in: first), !text.isEmpty { return textContent(text, in: first) }
        if let image = first.first(where: { UTType($0.uti)?.conforms(to: .image) == true }) { return imageContent(image.data) }
        return nil
    }

    private func textContent(_ text: String, in representations: [Representation]) -> Content {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if Self.isWebURL(trimmed) {
            return Content(kind: .link, identity: [Data(trimmed.utf8)], title: trimmed, searchText: trimmed)
        }
        let normalized = Data(text.precomposedStringWithCanonicalMapping.utf8)
        let title = String((trimmed.isEmpty ? text : trimmed).prefix(Self.maxTitleLength))
        let rich = Self.richTypes.lazy.compactMap { type in representations.first { $0.uti == type } }.first
        if let rich {
            return Content(kind: .rich, identity: [normalized, rich.data], title: title, searchText: text)
        }
        return Content(kind: .text, identity: [normalized], title: title, searchText: text)
    }

    private func imageContent(_ data: Data) -> Content {
        let size = ImageTools.pixelSize(of: data)
        let title = size.map { "\($0.width)×\($0.height)" } ?? ""
        var content = Content(kind: .image, identity: [data], title: title, searchText: "")
        if let size, size.width * size.height <= maxThumbnailPixels {
            content.thumbnail = ImageTools.thumbnail(of: data)
        }
        return content
    }

    private func files(in representations: [Representation]) -> Content? {
        let urls = representations
            .filter { $0.uti == Self.fileURL }
            .compactMap { URL(dataRepresentation: $0.data, relativeTo: nil) }
            .filter(\.isFileURL)
        guard let first = urls.first else { return nil }
        let title = first.lastPathComponent
        let searchText = urls.map { "\($0.lastPathComponent)\n\($0.path)" }.joined(separator: "\n")
        let identity = urls.map(\.standardizedFileURL.absoluteString).sorted().map { Data($0.utf8) }
        return Content(kind: .file, identity: identity, title: title, searchText: searchText)
    }

    public static func plainText(in representations: [Representation]) -> String? {
        if let utf8 = representations.first(where: { $0.uti == plainTextUTF8 }) {
            return String(decoding: utf8.data, as: UTF8.self)
        }
        guard let utf16 = representations.first(where: { $0.uti == plainTextUTF16 }) else { return nil }
        // NSPasteboard 給的 UTF-16 是本機位元組序（小端）且通常沒有 BOM；有 BOM 時交給 Foundation 判斷。
        let hasBOM = utf16.data.starts(with: [0xFF, 0xFE]) || utf16.data.starts(with: [0xFE, 0xFF])
        return String(data: utf16.data, encoding: hasBOM ? .utf16 : .utf16LittleEndian)
    }

    /// 整段（去掉頭尾空白後）就是一個 http/https 網址，中間沒有空白。
    static func isWebURL(_ text: String) -> Bool {
        guard !text.contains(where: \.isWhitespace),
              let url = URL(string: text),
              let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https",
              let host = url.host(), !host.isEmpty
        else { return false }
        return true
    }

    /// sha256(種類 ‖ 0 ‖ 第一段 ‖ 0 ‖ 第二段 …)：加上種類，不同種類剛好 bytes 相同也不會被當成同一筆。
    static func checksum(kind: ClipKind, parts: [Data]) -> Data {
        var hasher = SHA256()
        hasher.update(data: Data(kind.rawValue.utf8))
        for part in parts {
            hasher.update(data: Data([0]))
            hasher.update(data: part)
        }
        return Data(hasher.finalize())
    }
}
