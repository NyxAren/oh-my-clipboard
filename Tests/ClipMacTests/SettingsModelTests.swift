import AppKit
import Carbon.HIToolbox
import ClipCore
import Foundation
import Testing
@testable import ClipMac

private final class FakeLoginItem: LoginItem {
    var status: LoginItemStatus = .disabled
    var failure: Error?
    func setEnabled(_ enabled: Bool) throws {
        if let failure { throw failure }
        status = enabled ? .enabled : .disabled
    }
}

private struct Boom: Error {}
private let now = Date(timeIntervalSince1970: 1_800_000_000)
private let day: TimeInterval = 86_400

/// `#expect(try await …)` 放在 closure 裡時，巨集展開會讓 closure 推斷不出 throws；讀不到就回 -1。
private func storedCount(_ store: ClipStore) async -> Int {
    (try? await store.count()) ?? -1
}

/// 獨立的 UserDefaults suite 與記憶體 DB；ages 是每筆距今幾秒。
private func makeModel(ages: [TimeInterval] = [], login: FakeLoginItem = FakeLoginItem(),
                       _ body: (SettingsModel, ClipStore, AppSettings) async throws -> Void) async throws {
    let name = "oh-my-clipboard-test-\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: name)!
    defer { defaults.removePersistentDomain(forName: name) }
    let store = try ClipStore(path: ":memory:")
    for (offset, age) in ages.enumerated() {
        _ = try await store.upsert(makeClip("clip \(offset)", at: now.timeIntervalSince1970 - age))
    }
    let settings = AppSettings(defaults: defaults)
    let model = SettingsModel(settings: settings, store: store, loginItem: login, now: { now })
    await model.refresh()
    try await body(model, store, settings)
}

struct SettingsModelTests {
    /// 錄快捷鍵時先停掉全域快捷鍵（不然按下目前的組合會叫出面板），錄到就存起來並恢復。
    @Test func recordingAShortcutSavesItAndResumesTheHotKey() async throws {
        try await makeModel { model, _, settings in
            var recording: [Bool] = []
            model.onRecordingHotKeyChange = { recording.append($0) }
            model.startRecordingHotKey()
            #expect(model.isRecordingHotKey)
            #expect(model.handleRecordingKey(keyCode: UInt16(kVK_ANSI_K), modifiers: [.control, .option]))
            #expect(settings.hotKey == KeyCombo(keyCode: kVK_ANSI_K, modifiers: controlKey | optionKey))
            #expect(!model.isRecordingHotKey)
            #expect(recording == [true, false])
        }
    }

    @Test func recordingAPlainKeyAsksForAModifierAndKeepsListening() async throws {
        try await makeModel { model, _, settings in
            model.startRecordingHotKey()
            defer { model.stopRecordingHotKey() }
            #expect(model.handleRecordingKey(keyCode: UInt16(kVK_ANSI_K), modifiers: []), "吃掉按鍵，不要打進別的欄位")
            #expect(model.isRecordingHotKey)
            #expect(model.hotKeyHint != nil)
            #expect(settings.hotKey == .commandShiftV)
        }
    }

    @Test func escapeCancelsRecording() async throws {
        try await makeModel { model, _, settings in
            model.startRecordingHotKey()
            model.handleRecordingKey(keyCode: UInt16(kVK_Escape), modifiers: [])
            #expect(!model.isRecordingHotKey)
            #expect(settings.hotKey == .commandShiftV)
        }
    }

    @Test func keysAreNotSwallowedWhenNotRecording() async throws {
        try await makeModel { model, _, _ in
            #expect(!model.handleRecordingKey(keyCode: UInt16(kVK_ANSI_K), modifiers: [.command]))
        }
    }

    /// 換語言要重新啟動才生效；選回原本的語言就不用。
    @Test func changingTheLanguageAsksForARelaunch() async throws {
        try await makeModel { model, _, _ in
            let name = "oh-my-clipboard-test-\(UUID().uuidString)"
            defer { UserDefaults(suiteName: name)!.removePersistentDomain(forName: name) }
            model.language = InterfaceLanguage(defaults: UserDefaults(suiteName: name)!, domain: name)
            #expect(model.selectedLanguage == nil)
            #expect(!model.needsRelaunch)
            model.setLanguage("en")
            #expect(model.selectedLanguage == "en")
            #expect(model.language?.current == "en")
            #expect(model.needsRelaunch)
            model.setLanguage(nil)
            #expect(!model.needsRelaunch)

            var relaunched = false
            model.onRelaunch = { relaunched = true }
            model.relaunch()
            #expect(relaunched)
        }
    }

    @Test func resetRestoresCommandShiftV() async throws {
        try await makeModel { model, _, settings in
            settings.setHotKey(.controlOptionCommandV)
            model.resetHotKey()
            #expect(settings.hotKey == .commandShiftV)
        }
    }

    @Test func refreshShowsCountAndSize() async throws {
        try await makeModel(ages: [0, day]) { model, _, _ in
            #expect(model.itemCount == 2)
            #expect(model.databaseSize > 0)
        }
    }

    @Test func shorteningWithOlderClipsAsksFirst() async throws {
        try await makeModel(ages: [0, 10 * day, 20 * day]) { model, store, settings in
            await model.requestRetention(.week)
            #expect(model.pendingRetention == SettingsModel.PendingRetention(period: .week, count: 2))
            #expect(settings.retention == .year)
            #expect(await storedCount(store) == 3)

            await model.confirmRetention(try #require(model.pendingRetention))
            #expect(settings.retention == .week)
            #expect(await storedCount(store) == 1)
            #expect(model.itemCount == 1)
            #expect(model.pendingRetention == nil)
        }
    }

    /// SwiftUI 關掉 alert 時會先把 isPresented 設回 false（呼叫 cancel），按鈕的 Task 之後才跑。
    @Test func confirmingAfterTheAlertDismissedStillApplies() async throws {
        try await makeModel(ages: [0, 10 * day]) { model, store, settings in
            await model.requestRetention(.week)
            let pending = try #require(model.pendingRetention)
            model.cancelPendingRetention()
            await model.confirmRetention(pending)
            #expect(settings.retention == .week)
            #expect(await storedCount(store) == 1)
        }
    }

    @Test func cancellingChangesNothing() async throws {
        try await makeModel(ages: [0, 10 * day]) { model, store, settings in
            await model.requestRetention(.day)
            model.cancelPendingRetention()
            #expect(model.pendingRetention == nil)
            #expect(settings.retention == .year)
            #expect(await storedCount(store) == 2)
        }
    }

    @Test func nothingOlderAppliesRightAway() async throws {
        try await makeModel(ages: [0]) { model, _, settings in
            await model.requestRetention(.day)
            #expect(model.pendingRetention == nil)
            #expect(settings.retention == .day)
        }
    }

    @Test func foreverAppliesRightAwayAndKeepsEverything() async throws {
        try await makeModel(ages: [0, 5_000 * day]) { model, store, settings in
            await model.requestRetention(.forever)
            #expect(model.pendingRetention == nil)
            #expect(settings.retention == .forever)
            #expect(await storedCount(store) == 2)
        }
    }

    @Test func eraseDeletesEverything() async throws {
        try await makeModel(ages: [0, day]) { model, store, _ in
            await model.eraseHistory()
            #expect(await storedCount(store) == 0)
            #expect(model.itemCount == 0)
        }
    }

    @Test func loginItemToggleReportsFailures() async throws {
        let login = FakeLoginItem()
        try await makeModel(login: login) { model, _, _ in
            model.setLoginItemEnabled(true)
            #expect(model.loginStatus == .enabled)
            login.failure = Boom()
            model.setLoginItemEnabled(false)
            #expect(model.loginStatus == .enabled)
            #expect(model.errorMessage != nil)
        }
    }

    @Test func readsExcludedAppsFromTheirBundle() throws {
        let app = FileManager.default.temporaryDirectory.appending(path: "Fake-\(UUID().uuidString).app")
        let contents = app.appending(path: "Contents")
        try FileManager.default.createDirectory(at: contents, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: app) }
        let plist: [String: Any] = ["CFBundleIdentifier": "com.example.fake", "CFBundleName": "Fake", "CFBundlePackageType": "APPL"]
        try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
            .write(to: contents.appending(path: "Info.plist"))

        #expect(SettingsModel.excludedApp(at: app)?.bundleID == "com.example.fake")
        #expect(SettingsModel.excludedApp(at: FileManager.default.temporaryDirectory) == nil)
    }

    @Test func addingSomethingThatIsNotAnAppFails() async throws {
        try await makeModel { model, _, settings in
            #expect(!model.addExcludedApp(at: URL(fileURLWithPath: "/nonexistent/Nope.app")))
            #expect(settings.excludedApps.isEmpty)
        }
    }
}
