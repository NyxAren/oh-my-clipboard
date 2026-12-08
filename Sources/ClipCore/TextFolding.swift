import Foundation

public enum TextFolding {
    /// 搜尋用的正規化：去掉頭尾空白 → NFC → 轉小寫 → 去掉變音符號。
    /// 寫入 search_text 和解析查詢都用這個，MATCH 與 LIKE 兩邊才會一致。
    public static func fold(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
            .precomposedStringWithCanonicalMapping
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
            .precomposedStringWithCanonicalMapping
    }
}
