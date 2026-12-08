import AppKit

/// 卡片列面板：不會讓 app 變成前景 app 的浮動面板，蓋在 Dock 上面，跟著使用者切換的桌面出現。
final class ShelfPanel: NSPanel {
    /// keyDown 先交給它；回傳 true 就吃掉，false 照常送給 first responder（搜尋框打字、輸入法）。
    var keyHandler: ((NSEvent) -> Bool)?

    /// 左右下各留 `panelMargin`，高度固定。
    static func frame(in visibleFrame: NSRect) -> NSRect {
        let margin = ShelfMetrics.panelMargin
        return NSRect(x: visibleFrame.minX + margin, y: visibleFrame.minY + margin,
                      width: visibleFrame.width - 2 * margin, height: ShelfMetrics.panelHeight)
    }

    init() {
        super.init(contentRect: NSRect(x: 0, y: 0, width: 800, height: ShelfMetrics.panelHeight),
                   styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        level = .statusBar
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false  // 玻璃自己有陰影
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        animationBehavior = .none
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown, keyHandler?(event) == true { return }
        super.sendEvent(event)
    }

    /// 帶 ⌘ 的鍵會先走這裡（面板沒有 Edit 選單）。沒處理的會再經過 sendEvent，
    /// 所以 keyHandler 對同一個鍵可能被問兩次；回傳 false 的動作都沒有副作用，問兩次無妨。
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if keyHandler?(event) == true { return true }
        return super.performKeyEquivalent(with: event)
    }
}

extension ShelfFocus {
    /// 以真正的 first responder 判斷焦點：搜尋框在編輯時，first responder 是它的 field editor。
    /// 不能靠 controlTextDidBeginEditing，用滑鼠點進搜尋框時要等打了字才會收到。
    static func current(in window: NSWindow, searchField: NSTextField) -> ShelfFocus {
        guard let responder = window.firstResponder else { return .cards }
        if responder === searchField { return .search }
        if let editor = responder as? NSText, editor.delegate === searchField { return .search }
        return .cards
    }
}
