import AppKit
import ClipCore
import SwiftUI
import Testing
@testable import ClipMac

/// 螢幕鎖定（或顯示器睡眠）時視窗伺服器不推進 SwiftUI 的更新週期，捲動根本不會發生，
/// 靠實際捲動的測試會失敗，與面板程式無關。
private nonisolated let screenIsLocked: Bool = {
    let session = CGSessionCopyCurrentDictionary() as? [String: Any]
    return (session?["CGSSessionScreenIsLocked"] as? Bool) ?? false
}()

/// 選取外框畫在卡片外面 4 pt；捲動、面板高度都要把它算進去，不然外框會被切掉。
@MainActor
struct ShelfLayoutTests {
    /// 選取外框與卡片的距離（CardView 的 `.padding(-4)`）。
    static let ringOutset: CGFloat = 4

    private func makeShelf(width: CGFloat) async throws -> (NSWindow, ShelfModel) {
        let store = try ClipStore(path: ":memory:")
        for index in 0..<12 {
            _ = try await store.upsert(makeClip("clip \(index)", at: TimeInterval(1_000 + index)))
        }
        let model = ShelfModel(store: store)
        await model.reload()
        let root = ShelfRootView(
            model: model, cards: CardCache(appearance: AppAppearance(iconProvider: { _ in nil })),
            searchField: ShelfSearchField(), onSelect: { _ in }, onActivate: { _ in }
        )
        let window = NSWindow(contentRect: NSRect(x: -20_000, y: -20_000, width: width, height: ShelfMetrics.panelHeight),
                              styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let host = NSHostingView(rootView: root)
        host.sizingOptions = []
        window.contentView = host
        pump(seconds: 0.3)
        return (window, model)
    }

    private func pump(seconds: TimeInterval) {
        RunLoop.main.run(until: Date(timeIntervalSinceNow: seconds))
    }

    private func scrollView(in view: NSView) -> NSScrollView? {
        if let scroll = view as? NSScrollView { return scroll }
        return view.subviews.lazy.compactMap { self.scrollView(in: $0) }.first
    }

    /// 第 index 張卡片的左緣（文件座標）。第一張離面板邊緣 rowInset；這段留白可能是捲動區的
    /// contentInsets（不在文件裡），也可能是文件裡的 padding，所以扣掉 contentInsets。
    private func cardMinX(_ index: Int, in scroll: NSScrollView) -> CGFloat {
        ShelfMetrics.rowInset - scroll.contentInsets.left
            + CGFloat(index) * (ShelfMetrics.cardWidth + ShelfMetrics.cardSpacing)
    }

    @Test(.enabled(if: !screenIsLocked, "螢幕鎖定時 SwiftUI 不會更新捲動位置"))
    func movingRightKeepsTheSelectionRingInsideTheVisibleArea() async throws {
        let (window, model) = try await makeShelf(width: 800)
        defer { window.close() }
        for index in 1...6 {
            model.select(index: index)
            pump(seconds: 0.3)
        }
        let content = try #require(window.contentView)
        let scroll = try #require(scrollView(in: content))
        let visible = scroll.documentVisibleRect
        #expect(visible.maxX >= cardMinX(6, in: scroll) + ShelfMetrics.cardWidth + Self.ringOutset)
        #expect(visible.minX <= cardMinX(6, in: scroll) - Self.ringOutset)
    }

    @Test(.enabled(if: !screenIsLocked, "螢幕鎖定時 SwiftUI 不會更新捲動位置"))
    func movingBackLeftKeepsTheSelectionRingInsideTheVisibleArea() async throws {
        let (window, model) = try await makeShelf(width: 800)
        defer { window.close() }
        model.select(index: 11)
        pump(seconds: 0.3)
        model.select(index: 4)
        pump(seconds: 0.3)
        let content = try #require(window.contentView)
        let scroll = try #require(scrollView(in: content))
        let visible = scroll.documentVisibleRect
        #expect(visible.minX <= cardMinX(4, in: scroll) - Self.ringOutset)
        #expect(visible.maxX >= cardMinX(4, in: scroll) + ShelfMetrics.cardWidth + Self.ringOutset)
    }

    /// 「顯示捲軸」設成「永遠」時，隱藏的水平捲軸也會在底部佔掉 17 pt，卡片和外框會被切掉。
    @Test func theCardRowIsTallEnoughForTheSelectionRingAndShadow() async throws {
        let (window, _) = try await makeShelf(width: 800)
        defer { window.close() }
        let content = try #require(window.contentView)
        let scroll = try #require(scrollView(in: content))
        // 上下各要留 8 pt：外框 4 pt，再加上卡片陰影。
        #expect(scroll.contentView.frame.height >= ShelfMetrics.cardHeight + 2 * 8)
    }
}
