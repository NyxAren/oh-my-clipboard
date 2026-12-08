import AppKit
import ClipCore
import Foundation
import Observation
import os

/// 設定視窗的狀態與動作。縮短保留期限會刪掉舊項目，所以先算出會刪幾筆、等使用者確認。
@Observable
public final class SettingsModel {
    public struct PendingRetention: Equatable, Sendable {
        public let period: RetentionPeriod
        public let count: Int
    }

    public let settings: AppSettings
    public private(set) var itemCount = 0
    public private(set) var databaseSize = 0
    public private(set) var pendingRetention: PendingRetention?
    /// 檢查更新；app 會設好，截圖工具與測試可以不給。
    public var updates: Updater?
    /// 有沒有輔助使用權限；app 會定時更新，截圖工具與測試可以不給（不給就不顯示這一列）。
    public var isAccessibilityTrusted: Bool?
    /// 「打開系統設定」：app 會設好。
    @ObservationIgnored public var onOpenAccessibilitySettings: (() -> Void)?
    /// 「清除所有歷史…」的確認對話框開著沒（這版 SDK 的 @State 是巨集，Command Line Tools 跑不了，放這裡）。
    public var isConfirmingErase = false
    public private(set) var loginStatus: LoginItemStatus
    public private(set) var errorMessage: String?
    /// 正在等使用者按下新的快捷鍵。
    public private(set) var isRecordingHotKey = false
    /// 錄到不能用的組合時的提示。
    public private(set) var hotKeyHint: String?
    /// app 單獨使用的介面語言；app 會設好，截圖工具與測試可以不給（不給就不顯示這一列）。
    public var language: InterfaceLanguage? {
        didSet {
            launchLanguage = language?.current
            selectedLanguage = launchLanguage
        }
    }
    /// 設定裡選的語言；nil 是跟隨系統。
    public private(set) var selectedLanguage: String?
    /// 這次啟動時的選擇。語言要重新啟動才生效，跟它不同就提示重新啟動。
    @ObservationIgnored private var launchLanguage: String?
    /// 重新啟動 app，由 AppDelegate 設定。
    @ObservationIgnored public var onRelaunch: (() -> Void)?
    /// 快捷鍵註冊失敗的訊息，由 AppDelegate 填。
    public var hotKeyProblem: String?
    /// 開始（true）、結束（false）錄快捷鍵；AppDelegate 用它暫停全域快捷鍵，不然按下目前的組合會叫出面板。
    @ObservationIgnored public var onRecordingHotKeyChange: ((Bool) -> Void)?
    @ObservationIgnored private var keyMonitor: Any?

    @ObservationIgnored private let store: ClipStore
    @ObservationIgnored private let loginItem: LoginItem
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored private let calendar: Calendar
    @ObservationIgnored private let log = Logger(subsystem: "com.ohmyclipboard.OhMyClipboard", category: "settings")

    public init(
        settings: AppSettings, store: ClipStore, loginItem: LoginItem,
        now: @escaping () -> Date = { .now }, calendar: Calendar = .current
    ) {
        self.settings = settings
        self.store = store
        self.loginItem = loginItem
        self.now = now
        self.calendar = calendar
        loginStatus = loginItem.status
    }

    public func refresh() async {
        loginStatus = loginItem.status
        do {
            itemCount = try await store.count()
            databaseSize = try await store.databaseSize()
        } catch {
            fail(localized("Couldn’t read the size of your history"), error)
        }
    }

    /// 有項目會因此被刪掉時先設 `pendingRetention` 等確認；沒有就直接套用。
    public func requestRetention(_ period: RetentionPeriod) async {
        pendingRetention = nil
        guard period != settings.retention else { return }
        guard let cutoff = period.cutoff(before: now(), calendar: calendar) else {
            settings.setRetention(period)
            return
        }
        do {
            let count = try await store.count(copiedBefore: cutoff)
            if count > 0 {
                pendingRetention = PendingRetention(period: period, count: count)
            } else {
                settings.setRetention(period)
            }
        } catch {
            fail(localized("Couldn’t count the items that would be deleted"), error)
        }
    }

    /// 用 alert 交回來的值，不讀 `pendingRetention`：SwiftUI 關掉 alert 時會先清掉它，按鈕的 Task 才跑。
    public func confirmRetention(_ pending: PendingRetention) async {
        pendingRetention = nil
        settings.setRetention(pending.period)
        // 用確認當下的時間重算，對話框開著的這段時間不影響結果。
        if let cutoff = pending.period.cutoff(before: now(), calendar: calendar) {
            do {
                let deleted = try await store.deleteItems(copiedBefore: cutoff)
                log.notice("retention shortened to \(pending.period.rawValue, privacy: .public), deleted \(deleted) clips")
            } catch {
                fail(localized("Couldn’t delete old items"), error)
            }
        }
        await refresh()
    }

    public func cancelPendingRetention() {
        pendingRetention = nil
    }

    public func eraseHistory() async {
        do {
            let deleted = try await store.deleteItems(copiedBefore: .distantFuture)
            log.notice("erased history, deleted \(deleted) clips")
        } catch {
            fail(localized("Couldn’t clear history"), error)
        }
        await refresh()
    }

    public func rebuildIndex() async {
        do {
            try await store.rebuildSearchIndex()
            log.notice("rebuilt search index")
        } catch {
            fail(localized("Couldn’t rebuild the search index"), error)
        }
    }

    /// 選到的不是 app（讀不到 bundle id）時回傳 false。
    @discardableResult
    public func addExcludedApp(at url: URL) -> Bool {
        guard let app = Self.excludedApp(at: url) else {
            errorMessage = localized("“\(url.lastPathComponent)” isn’t an app")
            return false
        }
        settings.addExcludedApp(app)
        return true
    }

    public func removeExcludedApp(bundleID: String) {
        settings.removeExcludedApp(bundleID: bundleID)
    }

    public func setLoginItemEnabled(_ enabled: Bool) {
        do {
            try loginItem.setEnabled(enabled)
        } catch {
            fail(enabled ? localized("Couldn’t turn on Open at Login") : localized("Couldn’t turn off Open at Login"), error)
        }
        loginStatus = loginItem.status
    }

    public func startRecordingHotKey() {
        guard !isRecordingHotKey else { return }
        isRecordingHotKey = true
        hotKeyHint = nil
        onRecordingHotKeyChange?(true)
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            let keyCode = event.keyCode, modifiers = event.modifierFlags
            let consumed = MainActor.assumeIsolated { self?.handleRecordingKey(keyCode: keyCode, modifiers: modifiers) ?? false }
            return consumed ? nil : event
        }
    }

    public func stopRecordingHotKey() {
        guard isRecordingHotKey else { return }
        if let keyMonitor { NSEvent.removeMonitor(keyMonitor) }
        keyMonitor = nil
        isRecordingHotKey = false
        hotKeyHint = nil
        onRecordingHotKeyChange?(false)
    }

    /// 錄製中按下的鍵；回傳 true 表示吃掉這個按鍵（不再交給視窗）。
    @discardableResult
    func handleRecordingKey(keyCode: UInt16, modifiers: NSEvent.ModifierFlags) -> Bool {
        guard isRecordingHotKey else { return false }
        switch ShortcutRecording.interpret(keyCode: keyCode, modifiers: modifiers) {
        case .record(let combo):
            settings.setHotKey(combo)
            stopRecordingHotKey()
        case .cancel:
            stopRecordingHotKey()
        case .needsModifier:
            hotKeyHint = localized("Include ⌘, ⌃ or ⌥ (F1–F20 work on their own)")
        case .ignore:
            break
        }
        return true
    }

    public var needsRelaunch: Bool { selectedLanguage != launchLanguage }

    public func setLanguage(_ language: String?) {
        self.language?.set(language)
        selectedLanguage = language
    }

    public func relaunch() {
        onRelaunch?()
    }

    public func resetHotKey() {
        settings.setHotKey(.defaultShelf)
    }

    public func setSoundEffectsEnabled(_ enabled: Bool) {
        settings.setSoundEffectsEnabled(enabled)
    }

    public func setReceivesPrereleases(_ enabled: Bool) {
        settings.setReceivesPrereleases(enabled)
    }

    public func dismissError() {
        errorMessage = nil
    }

    public static func excludedApp(at url: URL) -> ExcludedApp? {
        guard let bundleID = Bundle(url: url)?.bundleIdentifier else { return nil }
        let displayName = FileManager.default.displayName(atPath: url.path)
        let name = displayName.hasSuffix(".app") ? String(displayName.dropLast(4)) : displayName
        return ExcludedApp(bundleID: bundleID, name: name)
    }

    private func fail(_ message: String, _ error: Error) {
        errorMessage = localized("\(message): \(error.localizedDescription)")
        log.error("\(message, privacy: .public): \(error, privacy: .public)")
    }
}
