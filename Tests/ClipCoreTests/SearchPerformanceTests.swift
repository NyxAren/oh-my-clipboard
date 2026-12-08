import Foundation
import Testing
@testable import ClipCore

extension Tag {
    @Tag static var performance: Self
}

/// 固定種子的亂數，讓每次產生的資料都一樣。
private struct SplitMix64: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

private let englishWords = """
    meeting budget report invoice project deadline review design swift sqlite clipboard paste
    search index window panel keyboard shortcut release version build commit branch merge
    customer order shipping address payment account password email calendar schedule note
    """.split(whereSeparator: \.isWhitespace).map(String.init)

private let chineseWords = """
    會議 預算 報告 發票 專案 期限 設計 剪貼簿 搜尋 索引 視窗 鍵盤 快捷鍵 版本 客戶 訂單
    地址 付款 帳號 行事曆 備忘錄 天氣 午餐 台北 高雄 工程師 文件 資料庫 測試 上線
    """.split(whereSeparator: \.isWhitespace).map(String.init)

private let apps: [(String, String)] = [
    ("com.apple.Safari", "Safari"), ("com.apple.Notes", "Notes"), ("com.microsoft.VSCode", "Code"),
    ("com.tinyspeck.slackmacgap", "Slack"), ("com.apple.Terminal", "Terminal"), ("jp.naver.line.mac", "LINE"),
]

private func generatedClips(count: Int) -> [NewClip] {
    var random = SplitMix64(state: 20_261_020)
    return (0..<count).map { index in
        let wordCount = Int.random(in: 5...80, using: &random)
        let text = (0..<wordCount).map { _ in
            Bool.random(using: &random)
                ? englishWords.randomElement(using: &random)!
                : chineseWords.randomElement(using: &random)!
        }.joined(separator: " ") + " #\(index)"
        let app = index % 1_000 == 0 ? ("com.example.RareApp", "RareApp") : apps.randomElement(using: &random)!
        let kind: ClipKind = [.text, .text, .text, .rich, .link, .image, .file].randomElement(using: &random)!
        return makeClip(text, kind: kind, at: 1_700_000_000 + Double(index) * 60, bundleID: app.0, appName: app.1)
    }
}

@Suite(.serialized, .tags(.performance))
struct SearchPerformanceTests {
    static let itemCount = 100_000
    /// GitHub Actions 的機器忽快忽慢（同一份程式碼一天內慢了一倍），CI 上預算放寬成 2 倍；
    /// 下面寫的數字才是真正的要求，在本機把關。
    static let budgetScale = ProcessInfo.processInfo.environment["CI"] == "true" ? 2 : 1
    /// 走索引、湊滿一頁就停的查詢。
    static let indexedBudget = Duration.milliseconds(30 * budgetScale)
    /// 照定義就得掃完整張表的查詢：少於 3 字又很少命中的詞（trigram 用不上），
    /// 以及很少命中的 app 篩選（同時比對兩個欄位的前綴）。搜尋在背景執行、有 debounce，100 ms 內感覺不到。
    static let fullScanBudget = Duration.milliseconds(100 * budgetScale)

    @Test func everyQueryKindStaysUnderBudgetAt100kItems() async throws {
        try await withTemporaryDirectory { directory in
            let store = try ClipStore(path: directory.appendingPathComponent("perf.sqlite").path)
            try await store.upsertAll(generatedClips(count: Self.itemCount))
            #expect(try await store.count() == Self.itemCount)

            let firstPage = try await store.search(SearchQuery())
            let cursor = try #require(firstPage.last.map(SearchCursor.init))
            let queries: [(input: String, cursor: SearchCursor?, budget: Duration)] = [
                ("", nil, Self.indexedBudget),
                ("", cursor, Self.indexedBudget),
                ("簿", nil, Self.indexedBudget),
                ("會議", nil, Self.indexedBudget),
                ("剪貼簿", nil, Self.indexedBudget),
                ("meeting", nil, Self.indexedBudget),
                ("budget 會議 report", nil, Self.indexedBudget),
                ("me", nil, Self.indexedBudget),
                ("#12345", nil, Self.indexedBudget),
                ("nothing-matches-this", nil, Self.indexedBudget),
                ("app:slack", nil, Self.indexedBudget),
                ("type:image", nil, Self.indexedBudget),
                ("date:2023-12", nil, Self.indexedBudget),
                ("app:com.apple type:link 剪貼簿 me", nil, Self.indexedBudget),
                ("zq", nil, Self.fullScanBudget),
                ("嗎", nil, Self.fullScanBudget),
                ("app:rareapp", nil, Self.fullScanBudget),
            ]

            for (input, cursor, budget) in queries {
                let query = SearchQuery.parse(input)
                var timings: [Duration] = []
                for _ in 0..<5 {
                    let clock = ContinuousClock()
                    let start = clock.now
                    _ = try await store.search(query, after: cursor)
                    timings.append(clock.now - start)
                }
                let median = timings.sorted()[timings.count / 2]
                #expect(median < budget, "「\(input)」\(cursor == nil ? "" : "（第 2 頁）") 中位數 \(median)，預算 \(budget)")
            }
        }
    }
}
