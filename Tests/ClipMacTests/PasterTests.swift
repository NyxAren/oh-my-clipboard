import AppKit
import ClipCore
import Testing
@testable import ClipMac

private final class FakePasteSystem: PasteSystem {
    var isAccessibilityTrusted = true
    var running: Set<pid_t> = [42]
    var frontmost: pid_t? = 42
    /// 呼叫 activate 後，前景要改成誰；nil 代表 activate 沒有效果。
    var frontmostAfterActivate: pid_t?
    /// 依序回傳的修飾鍵狀態；用完以後回傳空集合。
    var modifierStates: [CGEventFlags] = []
    /// 修飾鍵放開的那一刻，前景改成誰（模擬使用者在等待期間切走）。
    var frontmostWhenModifiersReleased: pid_t?
    private(set) var activated: [pid_t] = []
    private(set) var posted: [[CGEvent]] = []

    var heldModifiers: CGEventFlags {
        guard modifierStates.isEmpty else { return modifierStates.removeFirst() }
        if let next = frontmostWhenModifiersReleased { frontmost = next }
        return []
    }

    func isRunning(_ pid: pid_t) -> Bool { running.contains(pid) }
    func isFrontmost(_ pid: pid_t) -> Bool { frontmost == pid }

    func activate(_ pid: pid_t) {
        activated.append(pid)
        if let next = frontmostAfterActivate { frontmost = next }
    }

    func post(_ events: [CGEvent]) { posted.append(events) }
}

private let target = PasteTarget(pid: 42, name: "Notes")

private func plain(_ text: String) -> [Representation] {
    [Representation(pbIndex: 0, uti: "public.utf8-plain-text", data: Data(text.utf8))]
}

private let richHi = [
    Representation(pbIndex: 0, uti: "public.rtf", data: Data("{\\rtf1 hi}".utf8)),
    Representation(pbIndex: 0, uti: "public.utf8-plain-text", data: Data("hi".utf8)),
]

private func makePaster(
    _ system: FakePasteSystem,
    pasteboard: NSPasteboard = makeTestPasteboard(),
    modifierReleaseTimeout: Duration = .milliseconds(50)
) -> Paster {
    Paster(
        pasteboard: pasteboard, system: system,
        activationTimeout: .milliseconds(50), modifierReleaseTimeout: modifierReleaseTimeout,
        pollInterval: .milliseconds(1)
    )
}

struct PasterTests {
    @Test func pastesWhenTargetIsAlreadyFrontmost() async {
        let system = FakePasteSystem()
        let pasteboard = makeTestPasteboard()
        let paster = makePaster(system, pasteboard: pasteboard)

        let outcome = await paster.paste(plain("中文 ok"), into: target)

        #expect(outcome == .pasted)
        #expect(pasteboard.string(forType: .string) == "中文 ok")
        #expect(system.activated.isEmpty)
        #expect(system.posted.count == 1)
        #expect(system.posted.first?.map(\.type) == [.keyDown, .keyUp])
    }

    @Test func recordsChangeCountOfItsOwnWrite() async {
        let pasteboard = makeTestPasteboard()
        let paster = makePaster(FakePasteSystem(), pasteboard: pasteboard)

        _ = await paster.paste(plain("x"), into: target)

        #expect(paster.lastSelfWriteChangeCount == pasteboard.changeCount)
    }

    @Test func withoutAccessibilityLeavesTextOnClipboardAndPostsNothing() async {
        let system = FakePasteSystem()
        system.isAccessibilityTrusted = false
        let pasteboard = makeTestPasteboard()
        let paster = makePaster(system, pasteboard: pasteboard)

        let outcome = await paster.paste(plain("keep me"), into: target)

        #expect(outcome == .copiedOnly(.notTrusted))
        #expect(pasteboard.string(forType: .string) == "keep me")
        #expect(system.posted.isEmpty)
    }

    @Test func targetThatQuitIsReportedAndNothingIsPosted() async {
        let system = FakePasteSystem()
        system.running = []
        let paster = makePaster(system)

        #expect(await paster.paste(plain("x"), into: target) == .copiedOnly(.targetGone))
        #expect(system.posted.isEmpty)
    }

    @Test func reactivatesTargetWhenAnotherAppTookFront() async {
        let system = FakePasteSystem()
        system.frontmost = 7
        system.frontmostAfterActivate = 42
        let paster = makePaster(system)

        #expect(await paster.paste(plain("x"), into: target) == .pasted)
        #expect(system.activated == [42])
        #expect(system.posted.count == 1)
    }

    @Test func givesUpWhenTargetDoesNotComeBackInTime() async {
        let system = FakePasteSystem()
        system.frontmost = 7
        let paster = makePaster(system)

        #expect(await paster.paste(plain("x"), into: target) == .copiedOnly(.targetNotFrontmost))
        #expect(system.posted.isEmpty)
    }

    @Test func waitsForHotKeyModifiersToBeReleasedBeforePosting() async {
        let system = FakePasteSystem()
        system.modifierStates = [[.maskCommand, .maskShift], [.maskCommand], []]
        // 逾時放寬：並行跑測試時三輪輪詢可能超過 50 ms，這裡要驗的是「會等」而不是逾時。
        let paster = makePaster(system, modifierReleaseTimeout: .seconds(5))

        #expect(await paster.paste(plain("x"), into: target) == .pasted)
        #expect(system.modifierStates.isEmpty)
        #expect(system.posted.count == 1)
    }

    @Test func stillPastesIfModifiersAreHeldPastTheTimeout() async {
        let system = FakePasteSystem()
        system.modifierStates = Array(repeating: [.maskShift], count: 10_000)
        let paster = makePaster(system)

        #expect(await paster.paste(plain("x"), into: target) == .pasted)
        #expect(system.posted.count == 1)
    }

    @Test func doesNotPostIfAnotherAppTookFrontWhileWaitingForModifiers() async {
        let system = FakePasteSystem()
        system.modifierStates = [[.maskCommand, .maskShift]]
        system.frontmostWhenModifiersReleased = 7
        let paster = makePaster(system)

        #expect(await paster.paste(plain("x"), into: target) == .copiedOnly(.targetNotFrontmost))
        #expect(system.posted.isEmpty)
    }

    @Test func writesEveryRepresentationBack() async {
        let pasteboard = makeTestPasteboard()
        let paster = makePaster(FakePasteSystem(), pasteboard: pasteboard)
        #expect(await paster.paste(richHi, into: target) == .pasted)
        #expect(pasteboard.pasteboardItems?.first?.data(forType: .rtf) == Data("{\\rtf1 hi}".utf8))
        #expect(paster.lastSelfWriteChangeCount == pasteboard.changeCount)
    }

    @Test func plainTextModeWritesOnlyText() async {
        let pasteboard = makeTestPasteboard()
        let paster = makePaster(FakePasteSystem(), pasteboard: pasteboard)
        _ = await paster.paste(richHi, plainTextOnly: true, into: target)
        #expect(pasteboard.pasteboardItems?.first?.types == [.string])
    }

    @Test func copyWritesWithoutPostingKeys() {
        let system = FakePasteSystem()
        let pasteboard = makeTestPasteboard()
        let paster = makePaster(system, pasteboard: pasteboard)
        paster.copy(plain("c"))
        #expect(pasteboard.string(forType: .string) == "c")
        #expect(system.posted.isEmpty)
        #expect(paster.lastSelfWriteChangeCount == pasteboard.changeCount)
    }
}
