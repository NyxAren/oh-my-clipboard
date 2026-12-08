import AppKit
import ClipCore
import Testing
@testable import ClipMac

/// 不碰系統的 PasteSystem：沒有輔助使用權限，什麼都不送。
private struct InertPasteSystem: PasteSystem {
    var isAccessibilityTrusted: Bool { false }
    var heldModifiers: CGEventFlags { [] }
    func isRunning(_: pid_t) -> Bool { false }
    func isFrontmost(_: pid_t) -> Bool { false }
    func activate(_: pid_t) {}
    func post(_: [CGEvent]) {}
}

@MainActor
private func makeController() async throws -> (ShelfController, NSPasteboard) {
    let store = try ClipStore(path: ":memory:")
    _ = try await store.upsert(makeClip("secret"))
    let pasteboard = makeTestPasteboard()
    let controller = ShelfController(store: store, paster: Paster(pasteboard: pasteboard, system: InertPasteSystem()))
    await controller.model.reload()
    return (controller, pasteboard)
}

/// 讀取內容要等資料庫；這段期間面板被關掉（按到外面、又按一次 Enter 而第一次已經在貼）就不能再貼。
struct ShelfControllerTests {
    @Test func closedPanelDoesNotPasteWhatFinishedLoadingLater() async throws {
        let (controller, pasteboard) = try await makeController()
        #expect(!controller.isVisible)
        await controller.paste(plainText: false).value
        #expect(pasteboard.pasteboardItems?.isEmpty ?? true)
    }

    @Test func closedPanelDoesNotCopyWhatFinishedLoadingLater() async throws {
        let (controller, pasteboard) = try await makeController()
        await controller.copySelected().value
        #expect(pasteboard.pasteboardItems?.isEmpty ?? true)
    }
}
