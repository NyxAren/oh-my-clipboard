import Testing
@testable import ClipCore

struct TextFoldingTests {
    @Test(arguments: [
        ("Hello World", "hello world"),
        ("  padded\n\t", "padded"),
        ("Café Crème", "cafe creme"),
        ("ÅNGSTRÖM", "angstrom"),
        ("e\u{301}", "e"),                  // NFD 的 é 也要變成 e
        ("剪貼簿 Clipboard", "剪貼簿 clipboard"),
        ("注音ㄅㄆㄇˇ", "注音ㄅㄆㄇˇ"),
        ("", ""),
    ])
    func folds(input: String, expected: String) {
        #expect(TextFolding.fold(input) == expected)
    }

    @Test func foldingIsIdempotent() {
        let once = TextFolding.fold("  Ça Va? 中文 ÜBER ")
        #expect(TextFolding.fold(once) == once)
    }
}
