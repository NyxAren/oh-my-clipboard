import AppKit
import Testing
@testable import ClipMac

/// 選單列圖示：18×18 點的 template 圖（系統依選單列自動變黑或白），用路徑畫，任何解析度都清楚。
struct StatusBarIconTests {
    @Test func isTemplateAtMenuBarSize() {
        let image = StatusBarIcon.image(accessibilityDescription: "已記錄 3 筆")
        #expect(image.isTemplate)
        #expect(image.size == CGSize(width: 18, height: 18))
        #expect(image.accessibilityDescription == "已記錄 3 筆")
    }

    /// 在 2x 點陣上抽幾個點：卡片外框、色帶、閃光要有墨；卡片之間的縫、閃光周圍要是透明的。
    @Test func drawsStackedCardsAndSparkle() throws {
        let bitmap = try #require(StatusBarIcon.bitmap(scale: 2))
        func alpha(_ x: CGFloat, _ y: CGFloat) -> CGFloat {
            // 點座標（左上角原點）→ 像素
            bitmap.colorAt(x: Int(x * 2), y: Int(y * 2))?.alphaComponent ?? 0
        }
        #expect(alpha(7.7, 10) > 0.9, "最前面那張的色帶")
        #expect(alpha(1.6, 15) > 0.9, "最前面那張的左邊框")
        #expect(alpha(7.7, 14.5) < 0.1, "最前面那張色帶下方是空的")
        #expect(alpha(7.7, 6.3) > 0.9, "中間那張露出的上緣")
        #expect(alpha(7.7, 7.6) < 0.1, "中間那張和最前面那張之間的縫")
        #expect(alpha(7.7, 3.2) > 0.9, "最後面那張露出的上緣")
        #expect(alpha(14.6, 3.6) > 0.9, "閃光的中心")
        #expect(alpha(12.4, 1.4) < 0.1, "閃光的四芒之間是空的")
    }
}
