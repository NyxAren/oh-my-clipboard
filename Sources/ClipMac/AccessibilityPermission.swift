import ApplicationServices

public enum AccessibilityPermission {
    /// 回傳目前是否已取得「輔助使用」權限；`prompt` 為真且尚未授權時，系統會跳出授權提示。
    @discardableResult
    public static func isTrusted(prompt: Bool) -> Bool {
        // 等同 kAXTrustedCheckOptionPrompt；直接用字串可避開 Swift 6 對全域 C 變數的並行檢查。
        AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": prompt] as CFDictionary)
    }
}
