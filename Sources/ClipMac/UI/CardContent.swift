import AppKit
import ClipCore
import SwiftUI

/// 一張卡片要顯示的內容，與資料庫的 ClipItem 分開：卡片只需要畫面用得到的東西。
struct CardContent: Identifiable {
    enum Body {
        case text(String)
        case rich(AttributedString)
        case link(host: String, url: String)
        /// 沒有縮圖（解不開或太大）時是 nil，卡片改畫一個相片圖示。
        case image(NSImage?)
        case files([FileEntry])
    }

    struct FileEntry {
        let name: String
        let icon: NSImage
    }

    let id: Int64
    let kind: ClipKind
    let appName: String
    let appIcon: NSImage?
    let tint: Color
    let body: Body
    let date: Date
    /// 底部右側的說明，例如「128 字」、「3024×1964」、「2.4 MB」。
    let detail: String?
}

enum ShelfMetrics {
    static let chromePadding: CGFloat = 12
    static let topBarHeight: CGFloat = 34
    static let topBarSpacing: CGFloat = 8
    /// 卡片列上下的留白：選取外框畫在卡片外 4 pt，下面還有陰影，都要在捲動區裡面，不然會被切掉。
    static let rowVerticalInset: CGFloat = 8
    static let panelHeight: CGFloat =
        chromePadding + topBarHeight + topBarSpacing + cardHeight + 2 * rowVerticalInset + chromePadding
    static let panelCornerRadius: CGFloat = 26
    static let panelMargin: CGFloat = 16
    static let cardWidth: CGFloat = 224
    static let cardHeight: CGFloat = 222
    static let cardSpacing: CGFloat = 14
    /// 卡片列左右的留白：第一張卡片離面板邊緣的距離，捲到選中的卡片時也留這麼多，外框才不會被切掉。
    static let rowInset: CGFloat = 20
    static let cardCornerRadius: CGFloat = 16
    static let headerHeight: CGFloat = 52
    static let footerHeight: CGFloat = 28
}
