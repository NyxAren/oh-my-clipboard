import ClipCore
import Foundation

/// 測試用的剪貼內容；checksum 直接用文字本身，夠用來區分不同內容（與 ClipCoreTests 的同名 helper 相同）。
func makeClip(
    _ text: String,
    kind: ClipKind = .text,
    at seconds: TimeInterval = 1_000,
    bundleID: String? = "com.apple.Safari",
    appName: String? = "Safari",
    representations: [Representation]? = nil
) -> NewClip {
    NewClip(
        kind: kind,
        checksum: Data("\(kind.rawValue):\(text)".utf8),
        title: String(text.prefix(200)),
        searchText: text,
        sourceBundleID: bundleID,
        sourceAppName: appName,
        copiedAt: Date(timeIntervalSince1970: seconds),
        representations: representations
            ?? [Representation(pbIndex: 0, uti: "public.utf8-plain-text", data: Data(text.utf8))],
        thumbnail: nil
    )
}
