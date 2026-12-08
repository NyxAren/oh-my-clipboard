import Foundation

/// 介面文字的翻譯。原文是英文；翻譯放在 ClipMac 的資源裡（`en.lproj` 只有英文的單複數規則，其他語言各一個 `<語言>.lproj`）。
///
/// app 裡由系統照使用者的偏好語言挑。資源 bundle 的語言會被主程式限制，所以 app 的 Info.plist
/// 一定要列出 `CFBundleLocalizations`，不然一律是英文。截圖工具可以用 `use(language:)` 指定語言。
public enum L10n {
    /// 支援的語言，順序同 Info.plist 的 `CFBundleLocalizations`。
    nonisolated public static let languages = ["en", "zh-Hant", "zh-Hans", "ja", "ko", "es", "fr", "de"]

    nonisolated(unsafe) private static var override: (bundle: Bundle, locale: Locale)?

    nonisolated static var bundle: Bundle { override?.bundle ?? .module }

    /// 日期與數字的格式：語言跟翻譯實際挑到的語言一致（命令列工具與測試裡是英文），地區照系統設定。
    nonisolated public static var locale: Locale { override?.locale ?? systemLocale }

    nonisolated private static let systemLocale: Locale = {
        var components = Locale.Components(locale: .current)
        components.languageComponents = Locale.Language.Components(identifier: Bundle.module.preferredLocalizations.first ?? "en")
        return Locale(components: components)
    }()

    /// 固定使用某個語言（`L10n.languages` 其中之一）。只給截圖工具在啟動時呼叫；不支援的語言回傳 false。
    @discardableResult
    public static func use(language: String) -> Bool {
        guard languages.contains(language),
              let path = Bundle.module.path(forResource: language, ofType: "lproj"),
              let bundle = Bundle(path: path) else { return false }
        override = (bundle, Locale(identifier: language))
        return true
    }
}

/// 一段介面文字的翻譯；插入的數字照介面語言加上千分位。
nonisolated public func localized(_ value: String.LocalizationValue) -> String {
    String(localized: value, bundle: L10n.bundle, locale: L10n.locale)
}
