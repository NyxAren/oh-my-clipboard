import AppKit
import Observation
import Sparkle

/// 自動更新，交給 Sparkle：每天看一次 appcast，有新版就顯示更新內容，按「安裝更新」會下載、
/// 驗證簽章、替換 app 再重新啟動。選單列的小點與「更新到 X 版…」看 `pendingVersion`。
@Observable
public final class Updater: NSObject {
    /// 找到但還沒裝的新版本。「稍後提醒」時留著；略過這個版本、或之後檢查沒有新版時清掉。
    public private(set) var pendingVersion: String?
    /// 開發時直接跑執行檔沒有 Info.plist，就沒有版本號，也不建立 Sparkle。
    public let currentVersion: String?
    /// 狀態變了（給選單列的小點與那一行）。
    @ObservationIgnored public var onChange: (() -> Void)?

    @ObservationIgnored private let settings: AppSettings
    @ObservationIgnored private var controller: SPUStandardUpdaterController?
    /// 設定視窗的開關要跟著重畫，自己留一份（Sparkle 存在 UserDefaults）。
    private var checksAutomatically = false

    /// `startsUpdater`：截圖工具只要畫設定視窗，不啟動 Sparkle。
    public init(settings: AppSettings, currentVersion: String?, startsUpdater: Bool = true) {
        self.settings = settings
        self.currentVersion = currentVersion
        super.init()
        settings.onChange { [weak self] change in
            if change == .updateChannel { self?.channelChanged() }
        }
        guard currentVersion != nil, startsUpdater else {
            checksAutomatically = true
            return
        }
        let controller = SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: self, userDriverDelegate: self)
        self.controller = controller
        checksAutomatically = controller.updater.automaticallyChecksForUpdates
    }

    /// 開發版不能檢查，設定視窗就不顯示更新相關的選項。
    public var isAvailable: Bool { currentVersion != nil }

    public var automaticallyChecks: Bool { checksAutomatically }

    public func setAutomaticallyChecks(_ enabled: Bool) {
        controller?.updater.automaticallyChecksForUpdates = enabled
        checksAutomatically = enabled
    }

    /// 手動檢查，或從選單的「更新到 X 版…」叫回更新視窗。結果都由 Sparkle 的視窗顯示。
    public func checkForUpdates() {
        NSApp.activate()  // 選單列 app 不在前景，不先叫到前面的話視窗會被蓋住
        controller?.checkForUpdates(nil)
    }

    var allowedChannels: Set<String> { settings.receivesPrereleases ? ["beta"] : [] }

    /// 預先發行選項改了：關掉時收掉已經找到的測試版，再照新的頻道重新檢查。
    private func channelChanged() {
        if !settings.receivesPrereleases, let pendingVersion, AppVersion(pendingVersion)?.isPrerelease ?? false {
            setPending(nil)
        }
        if checksAutomatically { controller?.updater.checkForUpdatesInBackground() }
    }

    func found(version: String) { setPending(version) }
    func foundNothing() { setPending(nil) }
    func skipped() { setPending(nil) }
    /// 「稍後提醒」或關掉視窗：小點留著，下次檢查再提醒。
    func dismissed() {}

    private func setPending(_ version: String?) {
        guard version != pendingVersion else { return }
        pendingVersion = version
        onChange?()
    }
}

extension Updater: SPUUpdaterDelegate {
    public func allowedChannels(for _: SPUUpdater) -> Set<String> { allowedChannels }

    public func versionComparator(for _: SPUUpdater) -> (any SUVersionComparison)? { SemanticVersionComparator() }

    public func updater(_: SPUUpdater, didFindValidUpdate item: SUAppcastItem) {
        found(version: item.displayVersionString)
    }

    public func updaterDidNotFindUpdate(_: SPUUpdater) {
        foundNothing()
    }

    public func updater(_: SPUUpdater, userDidMake choice: SPUUserUpdateChoice, forUpdate _: SUAppcastItem, state _: SPUUserUpdateState) {
        switch choice {
        case .skip: skipped()
        case .dismiss: dismissed()
        case .install: break  // 裝完會重新啟動成新版
        @unknown default: break
        }
    }
}

extension Updater: SPUStandardUserDriverDelegate {
    /// 選單列 app：自動檢查找到新版時照樣跳出更新視窗（每一版只跳一次，「稍後提醒」隔天再跳），
    /// 另外在選單列圖示加小點，視窗被蓋住或關掉也看得到。
    public var supportsGentleScheduledUpdateReminders: Bool { true }

    public func standardUserDriverWillHandleShowingUpdate(_: Bool, forUpdate update: SUAppcastItem, state _: SPUUserUpdateState) {
        found(version: update.displayVersionString)
    }
}

/// 版本號照 semver 比（`0.2.0-beta.2` < `0.2.0-rc.1` < `0.2.0`），跟發版說明一致；
/// 看不懂的版本號交給 Sparkle 內建的比法。
nonisolated final class SemanticVersionComparator: NSObject, SUVersionComparison {
    func compareVersion(_ versionA: String, toVersion versionB: String) -> ComparisonResult {
        guard let a = AppVersion(versionA), let b = AppVersion(versionB) else {
            return SUStandardVersionComparator.default.compareVersion(versionA, toVersion: versionB)
        }
        return a < b ? .orderedAscending : (b < a ? .orderedDescending : .orderedSame)
    }
}
