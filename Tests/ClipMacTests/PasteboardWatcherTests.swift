import AppKit
import ClipCore
import Testing
@testable import ClipMac

/// 可以控制 secure input、前景 app 和自寫保護的假環境。
@MainActor
private final class FakeSystem {
    var secureInput = false
    var frontmost: ClipSource? = ClipSource(bundleID: "com.apple.Notes", appName: "備忘錄")
    var names: [String: String] = ["com.example.writer": "Writer"]
    var selfWrite: Int?

    var environment: WatcherEnvironment {
        WatcherEnvironment(
            isSecureInputEnabled: { self.secureInput },
            frontmostApplication: { self.frontmost },
            applicationName: { self.names[$0] }
        )
    }
}

/// 記錄有沒有人跟它要資料：用來證明被隱私規則擋下的內容根本沒被讀出來。
/// `whenAsked` 模擬來源 app 在我們讀到一半時又改了剪貼簿。
private final class RecordingProvider: NSObject, NSPasteboardItemDataProvider {
    var asked = false
    var whenAsked: () -> Void = {}
    func pasteboard(_: NSPasteboard?, item: NSPasteboardItem, provideDataForType type: NSPasteboard.PasteboardType) {
        asked = true
        item.setString("secret", forType: type)
        whenAsked()
    }
}

private let concealed = NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType")

private let now = Date(timeIntervalSince1970: 1_800_000_000)

@MainActor
private func makeWatcher(_ pasteboard: NSPasteboard, _ system: FakeSystem) -> PasteboardWatcher {
    PasteboardWatcher(
        pasteboard: pasteboard,
        policy: PrivacyPolicy(),
        environment: system.environment,
        selfWriteChangeCount: { system.selfWrite }
    )
}

private func write(_ text: String, to pasteboard: NSPasteboard, extra: [String: String] = [:]) {
    let item = NSPasteboardItem()
    item.setString(text, forType: .string)
    for (type, value) in extra { item.setString(value, forType: .init(type)) }
    pasteboard.clearContents()
    pasteboard.writeObjects([item])
}

struct PasteboardWatcherTests {
    @Test func ignoresWhatWasAlreadyThereAtLaunch() {
        let pasteboard = makeTestPasteboard()
        write("before launch", to: pasteboard)
        let watcher = makeWatcher(pasteboard, FakeSystem())
        #expect(watcher.poll(now: now) == .unchanged)
    }

    @Test func capturesNewContentWithFrontmostAppAsSource() {
        let pasteboard = makeTestPasteboard()
        let watcher = makeWatcher(pasteboard, FakeSystem())
        write("hello", to: pasteboard)

        #expect(watcher.poll(now: now) == .settling)
        #expect(watcher.poll(now: now) == .captured(CapturedPasteboard(
            representations: [Representation(pbIndex: 0, uti: "public.utf8-plain-text", data: Data("hello".utf8))],
            source: ClipSource(bundleID: "com.apple.Notes", appName: "備忘錄"),
            copiedAt: now,
            sequence: 1
        )))
        #expect(watcher.poll(now: now) == .unchanged)
    }

    @Test func declaredSourceWinsOverFrontmostApp() {
        let pasteboard = makeTestPasteboard()
        let watcher = makeWatcher(pasteboard, FakeSystem())
        write("x", to: pasteboard, extra: ["org.nspasteboard.source": "com.example.writer"])

        #expect(watcher.poll(now: now) == .settling)
        guard case .captured(let captured) = watcher.poll(now: now) else { Issue.record("not captured"); return }
        #expect(captured.source == ClipSource(bundleID: "com.example.writer", appName: "Writer"))
    }

    @Test func skipsOwnWrites() {
        let pasteboard = makeTestPasteboard()
        let system = FakeSystem()
        let watcher = makeWatcher(pasteboard, system)
        system.selfWrite = PasteboardWriter.writePlainText("pasted by us", to: pasteboard)

        #expect(watcher.poll(now: now) == .selfWrite)
        #expect(watcher.poll(now: now) == .unchanged)
    }

    @Test func skipsWhileSecureInputIsOnAndNeverCapturesItLater() {
        let pasteboard = makeTestPasteboard()
        let system = FakeSystem()
        let watcher = makeWatcher(pasteboard, system)
        system.secureInput = true
        write("password", to: pasteboard)

        #expect(watcher.poll(now: now) == .secureInput)
        system.secureInput = false
        #expect(watcher.poll(now: now) == .unchanged)
    }

    @Test func skipsMarkedTypesWithoutReadingTheData() {
        let pasteboard = makeTestPasteboard()
        let watcher = makeWatcher(pasteboard, FakeSystem())
        let provider = RecordingProvider()
        let item = NSPasteboardItem()
        item.setDataProvider(provider, forTypes: [.string])
        item.setData(Data(), forType: concealed)
        pasteboard.clearContents()
        pasteboard.writeObjects([item])

        #expect(watcher.poll(now: now) == .settling)
        #expect(watcher.poll(now: now) == .skipped(.markedType("org.nspasteboard.ConcealedType")))
        #expect(!provider.asked)
    }

    @Test func skipsExcludedFrontmostApp() {
        let pasteboard = makeTestPasteboard()
        let system = FakeSystem()
        system.frontmost = ClipSource(bundleID: "com.1password.1password", appName: "1Password")
        let watcher = makeWatcher(pasteboard, system)
        write("hunter2", to: pasteboard)

        #expect(watcher.poll(now: now) == .settling)
        system.frontmost = ClipSource(bundleID: "com.apple.Notes", appName: "備忘錄")
        // 來源以第一次看到時的前景 app 為準：複製完馬上切走也一樣擋得住。
        #expect(watcher.poll(now: now) == .skipped(.excludedApp("com.1password.1password")))
    }

    @Test func skipsExcludedDeclaredSource() {
        let pasteboard = makeTestPasteboard()
        let watcher = makeWatcher(pasteboard, FakeSystem())
        write("hunter2", to: pasteboard, extra: ["org.nspasteboard.source": "com.bitwarden.desktop"])

        #expect(watcher.poll(now: now) == .settling)
        #expect(watcher.poll(now: now) == .skipped(.excludedApp("com.bitwarden.desktop")))
    }

    @Test func clearedPasteboardIsDeliveredForClearBack() {
        // 清空的剪貼簿也交給 pipeline：瀏覽器擴充功能清掉密碼時，要回頭刪掉剛記下的那筆。
        let pasteboard = makeTestPasteboard()
        let watcher = makeWatcher(pasteboard, FakeSystem())
        pasteboard.clearContents()
        #expect(watcher.poll(now: now) == .settling)
        #expect(watcher.poll(now: now) == .captured(CapturedPasteboard(
            representations: [], source: ClipSource(bundleID: "com.apple.Notes", appName: "備忘錄"), copiedAt: now, sequence: 1
        )))
    }

    @Test func everyChangeGetsTheNextSequenceNumberEvenWhenSkipped() {
        let pasteboard = makeTestPasteboard()
        let system = FakeSystem()
        let watcher = makeWatcher(pasteboard, system)
        write("a", to: pasteboard)
        _ = watcher.poll(now: now)
        guard case .captured(let first) = watcher.poll(now: now) else { Issue.record("not captured"); return }
        system.selfWrite = PasteboardWriter.writePlainText("ours", to: pasteboard)
        #expect(watcher.poll(now: now) == .selfWrite)
        write("b", to: pasteboard)
        _ = watcher.poll(now: now)
        guard case .captured(let second) = watcher.poll(now: now) else { Issue.record("not captured"); return }
        #expect(first.sequence == 1)
        #expect(second.sequence == 3)
    }

    @Test func policyCanBeReplacedWhileRunning() {
        let pasteboard = makeTestPasteboard()
        let watcher = makeWatcher(pasteboard, FakeSystem())
        watcher.policy = PrivacyPolicy(excludedBundleIDs: ["com.apple.Notes"])
        write("note", to: pasteboard)
        #expect(watcher.poll(now: now) == .settling)
        #expect(watcher.poll(now: now) == .skipped(.excludedApp("com.apple.Notes")))
    }

    @Test func secureInputIsJudgedWhenTheCopyIsFirstSeen() {
        let pasteboard = makeTestPasteboard()
        let system = FakeSystem()
        let watcher = makeWatcher(pasteboard, system)
        write("ordinary text", to: pasteboard)

        #expect(watcher.poll(now: now) == .settling)
        system.secureInput = true
        guard case .captured = watcher.poll(now: now) else { Issue.record("not captured"); return }
    }

    @Test func skipsMarkerAddedAfterTheFirstSighting() {
        let pasteboard = makeTestPasteboard()
        let watcher = makeWatcher(pasteboard, FakeSystem())
        write("hunter2", to: pasteboard)

        #expect(watcher.poll(now: now) == .settling)
        // 密碼管理器常分兩次呼叫寫入：先寫字串、再補標記，changeCount 不會變。
        pasteboard.setData(Data(), forType: concealed)
        #expect(watcher.poll(now: now) == .skipped(.markedType(concealed.rawValue)))
    }

    @Test func skipsMarkerAddedWhileReading() {
        let pasteboard = makeTestPasteboard()
        let watcher = makeWatcher(pasteboard, FakeSystem())
        let provider = RecordingProvider()
        provider.whenAsked = { pasteboard.setData(Data(), forType: concealed) }
        let item = NSPasteboardItem()
        item.setDataProvider(provider, forTypes: [.string])
        pasteboard.clearContents()
        pasteboard.writeObjects([item])

        #expect(watcher.poll(now: now) == .settling)
        #expect(watcher.poll(now: now) == .skipped(.markedType(concealed.rawValue)))
    }

    @Test func discardsWhatWasReadIfTheContentChangedMeanwhile() {
        let pasteboard = makeTestPasteboard()
        let watcher = makeWatcher(pasteboard, FakeSystem())
        let provider = RecordingProvider()
        provider.whenAsked = { write("newer", to: pasteboard) }
        let item = NSPasteboardItem()
        item.setDataProvider(provider, forTypes: [.string])
        pasteboard.clearContents()
        pasteboard.writeObjects([item])

        #expect(watcher.poll(now: now) == .settling)
        // 讀到一半被換掉：丟掉讀到的，換成等新內容穩定。
        #expect(watcher.poll(now: now) == .settling)
        guard case .captured(let captured) = watcher.poll(now: now) else { Issue.record("not captured"); return }
        #expect(captured.representations.map(\.data) == [Data("newer".utf8)])
    }

    @Test func timerDeliversCaptures() async throws {
        let pasteboard = makeTestPasteboard()
        let watcher = makeWatcher(pasteboard, FakeSystem())
        var delivered: [CapturedPasteboard] = []
        watcher.start(interval: .milliseconds(10), onCapture: { delivered.append($0) })
        defer { watcher.stop() }
        write("tick", to: pasteboard)

        // 上限只是保險：一收到就跳出。測試目標整個跑在主執行緒上，CI 機器慢的時候計時器要等好幾秒才輪得到。
        let deadline = ContinuousClock.now + .seconds(10)
        while delivered.isEmpty && ContinuousClock.now < deadline { try await Task.sleep(for: .milliseconds(10)) }
        #expect(delivered.map(\.representations.first?.data) == [Data("tick".utf8)])

        watcher.stop()
        write("after stop", to: pasteboard)
        try await Task.sleep(for: .milliseconds(50))
        #expect(delivered.count == 1)
    }

    @Test func timerReportsSkips() async throws {
        let pasteboard = makeTestPasteboard()
        let watcher = makeWatcher(pasteboard, FakeSystem())
        var skipped: [PollResult] = []
        watcher.start(interval: .milliseconds(10), onCapture: { _ in }, onSkip: { skipped.append($0) })
        defer { watcher.stop() }
        write("hunter2", to: pasteboard, extra: [concealed.rawValue: ""])

        // 上限只是保險：一收到就跳出。測試目標整個跑在主執行緒上，CI 機器慢的時候計時器要等好幾秒才輪得到。
        let deadline = ContinuousClock.now + .seconds(10)
        while skipped.isEmpty && ContinuousClock.now < deadline { try await Task.sleep(for: .milliseconds(10)) }
        #expect(skipped == [.skipped(.markedType(concealed.rawValue))])
    }
}
