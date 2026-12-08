import Foundation

/// app 單獨使用的介面語言。存在 app 自己偏好設定裡的 `AppleLanguages`，
/// 跟「系統設定 › 一般 › 語言與地區 › 應用程式」寫的是同一個值，兩邊會同步。重新啟動 app 後生效。
public struct InterfaceLanguage {
    static let key = "AppleLanguages"

    private let defaults: UserDefaults
    /// app 自己的偏好設定 domain（app 是 bundle ID）。只讀這一層：全域的 AppleLanguages 是系統語言，不算 app 的選擇。
    let domain: String

    public init(defaults: UserDefaults, domain: String) {
        self.defaults = defaults
        self.domain = domain
    }

    /// 選的語言（`L10n.languages` 其中之一）；nil 表示跟隨系統。系統設定裡選了不支援的語言時也是 nil，畫面會是英文。
    public var current: String? {
        (defaults.persistentDomain(forName: domain)?[Self.key] as? [String])?.first.flatMap(Self.supported)
    }

    public func set(_ language: String?) {
        if let language {
            defaults.set([language], forKey: Self.key)
        } else {
            defaults.removeObject(forKey: Self.key)
        }
    }

    /// 語言用自己的文字顯示，例如「English」「日本語」，不管現在的介面是哪種語言。
    /// 系統給的名稱有些是小寫（español），選單裡把第一個字改成大寫。
    public static func name(of language: String) -> String {
        let locale = Locale(identifier: language)
        guard let name = locale.localizedString(forIdentifier: language) else { return language }
        return name.prefix(1).uppercased(with: locale) + name.dropFirst()
    }

    /// 系統設定寫的值可能帶地區或文字：`en-US` → `en`、`es-419` → `es`；
    /// 中文看文字或地區，`zh-Hant-TW`、`zh-TW`、`zh-HK` 是繁體，`zh-CN`、`zh` 是簡體。不支援的語言回傳 nil。
    static func supported(_ identifier: String) -> String? {
        let language = Locale.Language(identifier: identifier)
        guard let code = language.languageCode?.identifier else { return nil }
        guard code == "zh" else { return L10n.languages.contains(code) ? code : nil }
        let traditionalRegions = ["TW", "HK", "MO"]
        let isTraditional = language.script == .hanTraditional
            || (language.script == nil && traditionalRegions.contains(language.region?.identifier ?? ""))
        return isTraditional ? "zh-Hant" : "zh-Hans"
    }
}
