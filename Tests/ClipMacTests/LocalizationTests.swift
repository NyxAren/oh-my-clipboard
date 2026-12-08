import Foundation
import Testing
@testable import ClipMac

/// repo 根目錄（這個檔案在 Tests/ClipMacTests/ 底下）。
nonisolated private let repoRoot = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
nonisolated private let resources = repoRoot.appendingPathComponent("Sources/ClipMac/Resources")

nonisolated private func swiftFiles(in directory: String) -> [URL] {
    let root = repoRoot.appendingPathComponent(directory)
    let files = FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil)?.compactMap { $0 as? URL } ?? []
    return files.filter { $0.pathExtension == "swift" }
}

nonisolated private func translations(_ language: String) throws -> [String: String] {
    let data = try Data(contentsOf: resources.appendingPathComponent("\(language).lproj/Localizable.strings"))
    return try #require(try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: String])
}

nonisolated private func languageBundle(_ language: String) throws -> Bundle {
    try #require(L10n.bundle.path(forResource: language, ofType: "lproj").flatMap(Bundle.init(path:)))
}

/// `localized("…")` 的字面內容；插值換成 `\u{0}`。手寫的掃描器，處理插值裡的括號與字串。
nonisolated private func localizedLiterals(in source: String) -> [String] {
    let chars = Array(source), marker = Array("localized(\"")
    var result: [String] = [], index = 0
    while index + marker.count <= chars.count {
        guard Array(chars[index..<index + marker.count]) == marker else { index += 1; continue }
        var cursor = index + marker.count, literal = ""
        while cursor < chars.count, chars[cursor] != "\"" {
            if chars[cursor] == "\\", chars[cursor + 1] == "(" {
                var depth = 1, inString = false
                cursor += 2
                while depth > 0 {
                    let char = chars[cursor]
                    if inString {
                        if char == "\\" { cursor += 1 } else if char == "\"" { inString = false }
                    } else if char == "\"" { inString = true } else if char == "(" { depth += 1 } else if char == ")" { depth -= 1 }
                    cursor += 1
                }
                literal.append("\u{0}")
            } else if chars[cursor] == "\\" {
                literal.append(chars[cursor + 1])
                cursor += 2
            } else {
                literal.append(chars[cursor])
                cursor += 1
            }
        }
        result.append(literal)
        index = cursor
    }
    return result
}

/// 佔位符的型別，照出現順序；`%2$@` 這種帶位置的照位置排。
nonisolated private func placeholders(_ format: String) -> [String] {
    let matches = format.matches(of: /%(?:(\d+)\$)?(lld|@|lf)/)
    let sorted = matches.enumerated().sorted { lhs, rhs in
        (lhs.element.1.flatMap { Int($0) } ?? lhs.offset + 1) < (rhs.element.1.flatMap { Int($0) } ?? rhs.offset + 1)
    }
    return sorted.map { String($0.element.2) }
}

/// 有翻譯檔的語言（英文是原文，只有單複數規則）。
nonisolated private let translatedLanguages = L10n.languages.filter { $0 != "en" }

struct LocalizationTests {
    @Test func everyInterfaceStringHasATranslationAndEveryTranslationIsUsed() throws {
        let keys = try translations("zh-Hant").keys
        let patterns = try keys.map { key in
            (key, try Regex("^" + key.split(separator: /%(?:\d+\$)?(?:lld|@|lf)/, omittingEmptySubsequences: false)
                .map { NSRegularExpression.escapedPattern(for: String($0)) }.joined(separator: "\u{0}") + "$"))
        }
        var used = Set<String>()
        for file in swiftFiles(in: "Sources/ClipMac") + swiftFiles(in: "Sources/OhMyClipboard") {
            for literal in localizedLiterals(in: try String(contentsOf: file, encoding: .utf8)) {
                let match = patterns.first { (try? $0.1.wholeMatch(in: literal)) != nil }
                #expect(match != nil, "\(file.lastPathComponent)：「\(literal.replacingOccurrences(of: "\u{0}", with: "%"))」沒有翻譯")
                if let match { used.insert(match.0) }
            }
        }
        #expect(Set(keys).subtracting(used).sorted() == [], "翻譯檔裡有程式沒在用的字串")
    }

    @Test(arguments: translatedLanguages)
    func everyLanguageTranslatesTheSameStrings(language: String) throws {
        #expect(try Set(translations(language).keys) == Set(translations("zh-Hant").keys))
        #expect(try translations(language).allSatisfy { !$0.value.isEmpty })
    }

    @Test(arguments: translatedLanguages)
    func translationsKeepTheSamePlaceholders(language: String) throws {
        for (key, value) in try translations(language) {
            #expect(placeholders(key) == placeholders(value), "\(language)：「\(key)」→「\(value)」")
        }
    }

    /// 單複數只能蓋掉翻譯檔裡有的字串，不然代表原文改了、這裡沒跟上。
    @Test(arguments: L10n.languages)
    func pluralRulesOnlyCoverKnownStrings(language: String) throws {
        let url = resources.appendingPathComponent("\(language).lproj/Localizable.stringsdict")
        guard let data = try? Data(contentsOf: url) else { return }
        let rules = try #require(try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any])
        #expect(Set(rules.keys).subtracting(try translations("zh-Hant").keys).sorted() == [])
    }

    /// 介面文字一律走 `localized`；中文只能出現在註解（截圖工具的假資料除外）。
    @Test func noChineseStringLiteralsInCode() throws {
        let chinese = /[\u{3400}-\u{9FFF}]/
        for file in swiftFiles(in: "Sources").filter({ !$0.path.contains("/ShelfSnapshot/") }) {
            for (number, line) in try String(contentsOf: file, encoding: .utf8).split(separator: "\n", omittingEmptySubsequences: false).enumerated() {
                let code = line.trimmingCharacters(in: .whitespaces)
                guard !code.hasPrefix("//") else { continue }
                let literals = code.matches(of: /"(?:[^"\\]|\\.)*"/).map(\.output)
                #expect(!literals.contains { $0.contains(chinese) }, "\(file.lastPathComponent):\(number + 1) 有中文字串")
            }
        }
    }

    @Test func englishUsesSingularAndPluralForms() throws {
        let english = try languageBundle("en"), locale = Locale(identifier: "en_US")
        func en(_ value: String.LocalizationValue) -> String { String(localized: value, bundle: english, locale: locale) }
        #expect(en("\(1) items") == "1 item")
        #expect(en("\(1234) items") == "1,234 items")
        #expect(en("\(1) items, \("70 kB")") == "1 item, 70 kB")
        #expect(en("Clear \(2) Items") == "Clear 2 Items")
        #expect(en("Delete \(1) items older than “\("1 Week")” and apply the new retention period?")
            == "Delete 1 item older than “1 Week” and apply the new retention period?")
        #expect(en("\(1) bytes") == "1 byte")
        #expect(en("Settings…") == "Settings…", "沒有複數的字串直接用原文")
    }

    @Test func traditionalChineseReordersAndFormatsArguments() throws {
        let chinese = try languageBundle("zh-Hant"), locale = Locale(identifier: "zh-Hant")
        func zh(_ value: String.LocalizationValue) -> String { String(localized: value, bundle: chinese, locale: locale) }
        #expect(zh("\(1234) items") == "1,234 個項目")
        #expect(zh("\(128) items, \("70 kB")") == "128 個項目，佔用 70 kB")
        #expect(zh("Delete \(3) items older than “\("一週")” and apply the new retention period?") == "要刪除 3 個超過「一週」的項目，並套用新的期限嗎？")
        #expect(zh("\("a.txt") and \(2) more") == "a.txt 及另外 2 個檔案")
        #expect(zh("Settings…") == "設定…")
    }

    /// 每種語言抽幾個：單複數、參數順序、數字格式。
    @Test func otherLanguagesPluralizeAndFormat() throws {
        func text(_ language: String, _ value: String.LocalizationValue) throws -> String {
            String(localized: value, bundle: try languageBundle(language), locale: Locale(identifier: language))
        }
        #expect(try text("es", "\(1) items") == "1 elemento")
        #expect(try text("es", "\(1234) items, \("70 kB")") == "1234 elementos, 70 kB")
        #expect(try text("de", "\(1) items in history") == "1 Eintrag im Verlauf")
        #expect(try text("de", "Delete \(2) items older than “\("1 Woche")” and apply the new retention period?")
            == "2 Einträge älter als „1 Woche“ löschen und die neue Aufbewahrungsdauer anwenden?")
        #expect(try text("fr", "\(1) characters") == "1 caractère")
        #expect(try text("fr", "\("a.txt") and \(1) more") == "a.txt et 1 autre")
        #expect(try text("fr", "\("a.txt") and \(3) more") == "a.txt et 3 autres")
        #expect(try text("ja", "\(5) items") == "5 件")
        #expect(try text("ko", "Couldn’t register \("⌘V"). Another app may be using it (\("-9878")).")
            == "⌘V을(를) 등록할 수 없습니다. 다른 앱에서 사용 중일 수 있습니다(-9878).")
        #expect(try text("zh-Hans", "\(128) items, \("70 kB")") == "128 个项目，占用 70 kB")
    }

    /// 每種語言的 README 段落數一樣，而且互相連到其他語言；翻譯的內容沒辦法自動比對，至少結構不能走樣。
    /// 英文版 README.md 在根目錄，其他語言在 readme/。
    /// 只讀檔案，不佔主執行緒：同時在跑的計時器測試（PasteboardWatcherTests）要靠主執行緒在 2 秒內輪到。
    @Test nonisolated func readmesStayInStep() throws {
        let translations = try FileManager.default
            .contentsOfDirectory(atPath: repoRoot.appendingPathComponent("readme").path)
            .filter { $0.hasPrefix("README.") && $0.hasSuffix(".md") }.sorted()
        let files = ["README.md"] + translations.map { "readme/\($0)" }
        #expect(files.count == L10n.languages.count)
        let english = try String(contentsOf: repoRoot.appendingPathComponent("README.md"), encoding: .utf8)
        let sections = english.components(separatedBy: "\n## ").count
        for file in files {
            let text = try String(contentsOf: repoRoot.appendingPathComponent(file), encoding: .utf8)
            #expect(text.components(separatedBy: "\n## ").count == sections, "\(file) 的段落數跟英文版不同")
            let inReadmeFolder = file.hasPrefix("readme/")
            for other in files where other != file {
                let href = switch (inReadmeFolder, other.hasPrefix("readme/")) {
                case (false, _): other
                case (true, true): String(other.dropFirst("readme/".count))
                case (true, false): "../\(other)"
                }
                #expect(text.contains("href=\"\(href)\""), "\(file) 沒有連到 \(other)")
            }
        }
    }

    @Test func onlySupportedLanguagesCanBeForced() {
        #expect(L10n.languages == ["en", "zh-Hant", "zh-Hans", "ja", "ko", "es", "fr", "de"])
        #expect(!L10n.use(language: "it"))
    }
}
