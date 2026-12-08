import Foundation

/// 瀏覽器擴充功能（Bitwarden 等）複製密碼時沒有隱私標記，會被記下來；它們 10 秒到 5 分鐘後
/// 把剪貼簿清成空字串（Safari）或 NUL（Chrome），而且只在剪貼簿還是它寫的值時才清。
/// 所以「上一筆來自瀏覽器、緊接著的下一次變更就是清空」時，把剛記下的那筆刪掉。
/// 清空當下的前景 app 不必是瀏覽器：5 分鐘後才清時，使用者多半已經切到別的 app。
public struct ClearBackTracker: Sendable {
    public static let browserBundleIDs: Set<String> = [
        "com.apple.Safari",
        "com.apple.SafariTechnologyPreview",
        "com.google.Chrome",
        "com.google.Chrome.canary",
        "company.thebrowser.Browser",  // Arc
        "company.thebrowser.dia",
        "com.microsoft.edgemac",
        "com.brave.Browser",
        "org.mozilla.firefox",
        "org.mozilla.firefoxdeveloperedition",
        "com.vivaldi.Vivaldi",
        "com.operasoftware.Opera",
        "com.kagi.kagimacOS",  // Orion
        "app.zen-browser.zen",
        "org.chromium.Chromium",
    ]

    /// Bitwarden 最長 5 分鐘後清除；多留 10 秒給輪詢和等內容穩定的時間。
    public static let window: TimeInterval = 5 * 60 + 10

    /// 要回刪的那筆。連 checksum 一起記：沒有 AUTOINCREMENT，id 可能已經被 ⌘Z 放回的另一筆重用。
    public struct Target: Equatable, Sendable {
        public let id: Int64
        public let checksum: Data
    }

    private var last: (target: Target, sequence: Int, copiedAt: Date)?

    public init() {}

    /// 剛新增了一筆。不是來自瀏覽器的就忘掉上一筆，之後的清空不刪任何東西。
    public mutating func recordStored(id: Int64, checksum: Data, sourceBundleID: String?, sequence: Int, copiedAt: Date) {
        guard let sourceBundleID, Self.browserBundleIDs.contains(sourceBundleID) else {
            last = nil
            return
        }
        last = (Target(id: id, checksum: checksum), sequence, copiedAt)
    }

    public mutating func reset() {
        last = nil
    }

    /// 剪貼簿被清空了：要刪的那筆。只觸發一次。
    public mutating func clearing(sequence: Int, at date: Date) -> Target? {
        defer { last = nil }
        guard let last, sequence == last.sequence + 1 else { return nil }
        let elapsed = date.timeIntervalSince(last.copiedAt)
        return (0...Self.window).contains(elapsed) ? last.target : nil
    }
}
