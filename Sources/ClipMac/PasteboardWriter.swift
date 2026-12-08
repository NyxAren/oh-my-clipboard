import AppKit

public enum PasteboardWriter {
    /// 清空 pasteboard 後寫入純文字，回傳寫入後的 changeCount，給擷取端的自寫保護使用。
    @discardableResult
    public static func writePlainText(_ text: String, to pasteboard: NSPasteboard) -> Int {
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
        return pasteboard.changeCount
    }
}
