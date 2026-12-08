/// 內容是從哪個 app 複製的。
public struct ClipSource: Equatable, Sendable {
    public let bundleID: String?
    public let appName: String?

    public init(bundleID: String?, appName: String?) {
        self.bundleID = bundleID
        self.appName = appName
    }
}
