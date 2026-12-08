import Foundation
import Testing
@testable import ClipMac

/// 每個測試一個獨立的 suite；InterfaceLanguage 讀寫的是這個 suite 自己的 domain。
private func withLanguage(_ body: (InterfaceLanguage, UserDefaults) throws -> Void) rethrows {
    let name = "oh-my-clipboard-test-\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: name)!
    defer { defaults.removePersistentDomain(forName: name) }
    try body(InterfaceLanguage(defaults: defaults, domain: name), defaults)
}

struct InterfaceLanguageTests {
    /// 系統的 AppleLanguages 一定有值（全域設定），不能拿來當成「app 自己選了語言」。
    @Test func followsTheSystemByDefault() {
        withLanguage { language, _ in #expect(language.current == nil) }
    }

    @Test func choosingALanguageWritesAppleLanguages() {
        withLanguage { language, defaults in
            language.set("zh-Hant")
            #expect(language.current == "zh-Hant")
            #expect(defaults.persistentDomain(forName: language.domain)?["AppleLanguages"] as? [String] == ["zh-Hant"])
            language.set(nil)
            #expect(language.current == nil)
            #expect(defaults.persistentDomain(forName: language.domain)?["AppleLanguages"] == nil)
        }
    }

    /// 「系統設定 › 語言與地區 › 應用程式」寫的值可能帶地區。
    @Test func readsWhatSystemSettingsWrites() {
        let cases: [(String, String?)] = [
            ("en-US", "en"), ("en", "en"), ("zh-Hant-TW", "zh-Hant"), ("zh-TW", "zh-Hant"), ("zh-HK", "zh-Hant"),
            ("zh-Hans", "zh-Hans"), ("zh-CN", "zh-Hans"), ("zh", "zh-Hans"), ("ja-JP", "ja"), ("ko", "ko"),
            ("es-419", "es"), ("es-MX", "es"), ("fr-CA", "fr"), ("de-CH", "de"), ("it", nil), ("pt-BR", nil),
        ]
        for (stored, expected) in cases {
            withLanguage { language, defaults in
                defaults.set([stored], forKey: "AppleLanguages")
                #expect(language.current == expected, "\(stored)")
            }
        }
    }

    @Test func languagesAreNamedInTheirOwnLanguage() {
        #expect(InterfaceLanguage.name(of: "en") == "English")
        #expect(InterfaceLanguage.name(of: "zh-Hant") == "\u{7E41}\u{9AD4}\u{4E2D}\u{6587}")
        #expect(InterfaceLanguage.name(of: "ko") == "\u{D55C}\u{AD6D}\u{C5B4}")
        // 系統給的是小寫（español），選單裡首字大寫。
        #expect(InterfaceLanguage.name(of: "es") == "Espa\u{F1}ol")
        #expect(InterfaceLanguage.name(of: "fr") == "Fran\u{E7}ais")
    }
}
