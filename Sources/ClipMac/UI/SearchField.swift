import AppKit
import SwiftUI

/// 面板的搜尋框：沒有邊框和底色的 NSSearchField，外框由 `SearchCapsule` 畫。
/// 用 AppKit 元件是為了輸入法（注音組字）和 field editor 的行為都跟系統一致。
final class ShelfSearchField: NSSearchField {
    init() {
        super.init(frame: .zero)
        isBordered = false
        isBezeled = false
        drawsBackground = false
        focusRingType = .none
        font = .systemFont(ofSize: 13)
        // 放大鏡由 SearchCapsule 畫，這裡只留清除按鈕。
        (cell as? NSSearchFieldCell)?.searchButtonCell = nil
        placeholderAttributedString = NSAttributedString(string: SearchPlaceholder.prompt, attributes: [
            .font: NSFont.systemFont(ofSize: 13),
            .foregroundColor: NSColor.tertiaryLabelColor,
        ])
        sendsSearchStringImmediately = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("not used") }
}

/// 把同一個 ShelfSearchField 放進 SwiftUI；控制器要直接操作它（焦點、清空），所以不在這裡建立。
struct SearchFieldHost: NSViewRepresentable {
    let field: ShelfSearchField

    func makeNSView(context _: Context) -> ShelfSearchField { field }
    func updateNSView(_: ShelfSearchField, context _: Context) {}
}
