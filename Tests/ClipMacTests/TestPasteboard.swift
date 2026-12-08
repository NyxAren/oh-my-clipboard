import AppKit

/// 每個測試各用一個具名的私有剪貼簿，絕對不碰 NSPasteboard.general。
func makeTestPasteboard() -> NSPasteboard {
    NSPasteboard(name: NSPasteboard.Name("oh-my-clipboard-test-\(UUID().uuidString)"))
}
