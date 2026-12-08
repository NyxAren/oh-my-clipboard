import ClipCore
import Foundation
import UniformTypeIdentifiers

/// Space 預覽要顯示的東西，從這筆的原始表示挑出來。
nonisolated enum PreviewContent: Equatable {
    /// 純文字預覽的上限，太長的文字 NSTextView 排版會卡。
    static let maxTextLength = 200_000

    case text(String)
    /// `public.rtf`、`com.apple.flat-rtfd`、`public.html` 的原始資料。
    case rich(Data, uti: String)
    case image(Data)
    case files([URL])
    case unavailable

    static func make(kind: ClipKind, representations: [Representation]) -> PreviewContent {
        switch kind {
        case .text, .link:
            return text(in: representations)
        case .rich:
            for type in ClipBuilder.richTypes {
                if let rich = representations.first(where: { $0.uti == type }) { return .rich(rich.data, uti: type) }
            }
            return text(in: representations)
        case .image:
            return representations.first { UTType($0.uti)?.conforms(to: .image) == true }.map { .image($0.data) } ?? .unavailable
        case .file:
            let urls = representations
                .filter { $0.uti == ClipBuilder.fileURL }
                .compactMap { URL(dataRepresentation: $0.data, relativeTo: nil) }
                .filter(\.isFileURL)
            return urls.isEmpty ? .unavailable : .files(urls)
        }
    }

    private static func text(in representations: [Representation]) -> PreviewContent {
        guard let text = ClipBuilder.plainText(in: representations), !text.isEmpty else { return .unavailable }
        return .text(String(text.prefix(maxTextLength)))
    }
}
