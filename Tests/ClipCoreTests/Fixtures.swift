import Foundation
@testable import ClipCore

/// 測試用的剪貼內容；checksum 直接用文字本身，夠用來區分不同內容。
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

func makeStore() throws -> ClipStore {
    try ClipStore(path: ":memory:")
}

/// 每個測試一個空的暫存資料夾，結束時刪掉。
func withTemporaryDirectory<T>(_ body: (URL) async throws -> T) async throws -> T {
    let directory = FileManager.default.temporaryDirectory
        .appendingPathComponent("ClipCoreTests-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: directory) }
    return try await body(directory)
}
