import ClipCore
import Foundation
import Observation

/// 使用者自己加進排除名單的 app。
public struct ExcludedApp: Codable, Hashable, Sendable {
    public let bundleID: String
    public let name: String

    public init(bundleID: String, name: String) {
        self.bundleID = bundleID
        self.name = name
    }
}

/// 存在 UserDefaults 的設定。改了會通知訂閱者，app 立刻套用，不必重開。
@Observable
public final class AppSettings {
    public enum Change: Equatable, Sendable {
        case retention, excludedApps, hotKey, soundEffects, updateChannel
    }

    private enum Key {
        static let retention = "RetentionPeriod"
        static let excludedApps = "ExcludedApps"
        static let hotKey = "HotKey"
        /// 舊版的「用 ⌘⇧V 叫出面板」開關，只在升級時讀一次。
        static let legacyUseCommandShiftV = "UseCommandShiftV"
        static let loginItemConfigured = "LoginItemConfigured"
        static let hasShownWelcome = "HasShownWelcome"
        static let soundEffectsEnabled = "SoundEffectsEnabled"
        static let receivesPrereleases = "ReceivesPrereleases"
    }

    public private(set) var retention: RetentionPeriod
    public private(set) var excludedApps: [ExcludedApp]
    /// 叫出面板的快捷鍵（預設 ⌘⇧V）。
    public private(set) var hotKey: KeyCombo
    /// 複製、貼上時的音效（預設開著）。
    public private(set) var soundEffectsEnabled: Bool
    /// 更新也包含測試版（appcast 裡 beta 頻道的版本，預設關著）。自動檢查的開關由 Sparkle 自己存。
    public private(set) var receivesPrereleases: Bool

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private var observers: [(Change) -> Void] = []

    public init(defaults: UserDefaults) {
        self.defaults = defaults
        // 讀不懂的值一律退回預設。
        retention = defaults.string(forKey: Key.retention).flatMap(RetentionPeriod.init(rawValue:)) ?? .defaultPeriod
        excludedApps = defaults.data(forKey: Key.excludedApps)
            .flatMap { try? JSONDecoder().decode([ExcludedApp].self, from: $0) } ?? []
        hotKey = defaults.dictionary(forKey: Key.hotKey).flatMap(KeyCombo.init(dictionary:))
            ?? (defaults.object(forKey: Key.legacyUseCommandShiftV) as? Bool == false ? .controlOptionCommandV : .defaultShelf)
        soundEffectsEnabled = defaults.object(forKey: Key.soundEffectsEnabled) as? Bool ?? true
        receivesPrereleases = defaults.bool(forKey: Key.receivesPrereleases)
    }

    /// 內建的密碼管理器名單一律排除，再加上使用者加的 app。
    public var privacyPolicy: PrivacyPolicy {
        PrivacyPolicy(excludedBundleIDs: PrivacyPolicy.defaultExcludedBundleIDs.union(excludedApps.map(\.bundleID)))
    }

    /// 第一次啟動時打開過「登入時自動啟動」了沒（之後使用者關掉就不再自動打開）。
    public var loginItemConfigured: Bool { defaults.bool(forKey: Key.loginItemConfigured) }

    public func markLoginItemConfigured() {
        defaults.set(true, forKey: Key.loginItemConfigured)
    }

    /// 歡迎視窗顯示過了沒（使用者關掉或按「開始使用」後就不再自動跳出）。
    public var hasShownWelcome: Bool { defaults.bool(forKey: Key.hasShownWelcome) }

    public func markWelcomeShown() {
        defaults.set(true, forKey: Key.hasShownWelcome)
    }

    public func onChange(_ handler: @escaping (Change) -> Void) {
        observers.append(handler)
    }

    public func setRetention(_ period: RetentionPeriod) {
        guard period != retention else { return }
        retention = period
        defaults.set(period.rawValue, forKey: Key.retention)
        notify(.retention)
    }

    /// 同一個 bundle id 只留一筆。
    public func addExcludedApp(_ app: ExcludedApp) {
        guard !excludedApps.contains(where: { $0.bundleID == app.bundleID }) else { return }
        saveExcludedApps(excludedApps + [app])
    }

    public func removeExcludedApp(bundleID: String) {
        guard excludedApps.contains(where: { $0.bundleID == bundleID }) else { return }
        saveExcludedApps(excludedApps.filter { $0.bundleID != bundleID })
    }

    public func setHotKey(_ combo: KeyCombo) {
        guard combo != hotKey else { return }
        hotKey = combo
        defaults.set(combo.dictionary, forKey: Key.hotKey)
        defaults.removeObject(forKey: Key.legacyUseCommandShiftV)
        notify(.hotKey)
    }

    public func setSoundEffectsEnabled(_ enabled: Bool) {
        guard enabled != soundEffectsEnabled else { return }
        soundEffectsEnabled = enabled
        defaults.set(enabled, forKey: Key.soundEffectsEnabled)
        notify(.soundEffects)
    }

    public func setReceivesPrereleases(_ enabled: Bool) {
        guard enabled != receivesPrereleases else { return }
        receivesPrereleases = enabled
        defaults.set(enabled, forKey: Key.receivesPrereleases)
        notify(.updateChannel)
    }

    private func saveExcludedApps(_ apps: [ExcludedApp]) {
        excludedApps = apps
        defaults.set(try? JSONEncoder().encode(apps), forKey: Key.excludedApps)
        notify(.excludedApps)
    }

    private func notify(_ change: Change) {
        for observer in observers { observer(change) }
    }
}
