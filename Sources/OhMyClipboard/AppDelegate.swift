import AppKit
import ClipCore
import ClipMac
import OSLog

/// 在背景記錄剪貼簿；按熱鍵叫出卡片列面板，選一筆貼回前景 app。
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let log = Logger(subsystem: "com.ohmyclipboard.OhMyClipboard", category: "capture")
    private let databaseURL: URL
    private let pasteboardName: String?
    private let settings = AppSettings(defaults: .standard)
    private var store: ClipStore?
    private var watcher: PasteboardWatcher?
    private var pipeline: CapturePipeline?
    private var shelf: ShelfController?
    private var scheduler: RetentionScheduler?
    private var settingsModel: SettingsModel?
    private var settingsWindow: SettingsWindowController?
    private var welcomeWindow: WelcomeWindowController?
    private let accessibility = AccessibilityMonitor()
    private var hotKey: HotKey?
    private var sounds: SoundPlayer?
    /// e2e 用私有剪貼簿時不連網，當成開發版不啟動 Sparkle。
    private lazy var updates = Updater(settings: settings, currentVersion: isProduction ? Self.appVersion : nil)
    /// 找到新版本時出現在選單最上面。
    private let updateItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private var statusItem: NSStatusItem?
    private let showItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let statusLine = NSMenuItem(title: localized("Opening database…"), action: nil, keyEquivalent: "")
    private let lastLine = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    /// 下面三行是警告：顯示時一直留在選單裡，選單列圖示也改成警告，不被之後的筆數更新蓋掉。
    private let hotKeyLine = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let corruptionLine = NSMenuItem(title: "", action: nil, keyEquivalent: "")

    init(databaseURL: URL, pasteboardName: String?) {
        self.databaseURL = databaseURL
        self.pasteboardName = pasteboardName
    }

    /// e2e 與測試用私有剪貼簿時不碰系統的登入項目。
    private var isProduction: Bool { pasteboardName == nil }

    func applicationDidFinishLaunching(_: Notification) {
        setUpStatusItem()
        settings.onChange { [weak self] change in self?.apply(change) }
        updates.onChange = { [weak self] in self?.refreshUpdateItem() }
        let url = databaseURL
        Task {
            do {
                // 開檔要跑 quick_check，DB 大的時候會花一點時間，不要卡住主執行緒。
                let store = try await Task.detached(priority: .userInitiated) {
                    try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
                    return try ClipStore(path: url.path)
                }.value
                if let moved = store.recoveredFromCorruption {
                    log.error("database was corrupt, moved aside to \(moved.path, privacy: .public)")
                    corruptionLine.title = localized("The database was damaged. The old file was saved as \(moved.lastPathComponent).")
                    corruptionLine.isHidden = false
                }
                startCapturing(into: store)
            } catch {
                log.error("cannot open database at \(url.path, privacy: .public): \(String(describing: error), privacy: .public)")
                show(status: localized("Couldn’t open the database: \(String(describing: error))"), alert: true)
            }
        }
    }

    private func startCapturing(into store: ClipStore) {
        self.store = store
        let pasteboard = pasteboardName.map { NSPasteboard(name: NSPasteboard.Name($0)) } ?? .general
        let pipeline = CapturePipeline(store: store) { [weak self] outcome in self?.handle(outcome) }
        // 貼回時寫的是同一個剪貼簿；自己寫入的內容不再記一次（Paster 會 bump 那一筆）。
        let paster = Paster(pasteboard: pasteboard)
        let watcher = PasteboardWatcher(pasteboard: pasteboard, policy: settings.privacyPolicy,
                                        selfWriteChangeCount: { paster.lastSelfWriteChangeCount })
        let log = log
        // e2e 用私有剪貼簿時不出聲。
        let settings = settings, isProduction = isProduction
        let sounds = SoundPlayer(isEnabled: { isProduction && settings.soundEffectsEnabled })
        self.sounds = sounds
        // 只要複製成功就響，記不記進歷史都一樣（排除的 app、密碼也響），使用者才確定真的複製到了。
        watcher.start(onCapture: { captured in
                          sounds.play(SoundEffect.forPoll(.captured(captured)))
                          pipeline.enqueue(captured)
                      },
                      onSkip: { skipped in
                          sounds.play(SoundEffect.forPoll(skipped))
                          log.notice("skipped pasteboard change: \(String(describing: skipped), privacy: .public)")
                      })
        self.pipeline = pipeline
        self.watcher = watcher

        let scheduler = RetentionScheduler(store: store, period: settings.retention)
        scheduler.start()
        self.scheduler = scheduler

        let loginItem: LoginItem = isProduction ? MainAppLoginItem() : DisabledLoginItem()
        if isProduction { enableLoginItemOnFirstLaunch(loginItem) }
        let settingsModel = SettingsModel(settings: settings, store: store, loginItem: loginItem)
        settingsModel.updates = updates
        settingsModel.onRecordingHotKeyChange = { [weak self] recording in self?.pauseHotKey(recording) }
        // 語言存在 app 自己的偏好設定；直接跑執行檔（開發、測試）時沒有 bundle，不給選。
        if isProduction, Bundle.main.bundleURL.pathExtension == "app", let bundleID = Bundle.main.bundleIdentifier {
            settingsModel.language = InterfaceLanguage(defaults: .standard, domain: bundleID)
            settingsModel.onRelaunch = { [weak self] in self?.relaunch() }
        }
        self.settingsModel = settingsModel
        settingsModel.isAccessibilityTrusted = accessibility.isTrusted
        settingsModel.onOpenAccessibilitySettings = { [weak self] in self?.openAccessibilitySettings() }
        accessibility.onChange = { [weak self] trusted in self?.settingsModel?.isAccessibilityTrusted = trusted }
        settingsWindow = SettingsWindowController(model: settingsModel, accessibility: accessibility)
        let welcomeWindow = WelcomeWindowController(
            monitor: accessibility,
            hotKeyName: { [settings] in settings.hotKey.displayName },
            openAccessibilitySettings: { [weak self] in self?.openAccessibilitySettings() },
            onDismiss: { [settings] in settings.markWelcomeShown() })
        // 關掉後放掉，視窗與裡面的觀察才會釋放。
        welcomeWindow.onClose = { [weak self] in self?.welcomeWindow = nil }
        self.welcomeWindow = welcomeWindow
        if isProduction, !settings.hasShownWelcome { welcomeWindow.show() }

        let shelf = ShelfController(store: store, paster: paster)
        shelf.onSound = { sounds.play($0) }
        shelf.onOpenSettings = { [weak self] in self?.openSettings() }
        self.shelf = shelf
        log.info("capturing \(pasteboard.name.rawValue, privacy: .public) into \(self.databaseURL.path, privacy: .public)")
        refreshCount()
        registerHotKey()
    }

    /// 第一次啟動時打開「登入時自動啟動」；之後使用者在設定關掉就不再自動打開。
    private func enableLoginItemOnFirstLaunch(_ loginItem: LoginItem) {
        guard !settings.loginItemConfigured else { return }
        do {
            try loginItem.setEnabled(true)
            log.notice("registered login item on first launch")
        } catch {
            log.error("cannot register login item: \(String(describing: error), privacy: .public)")
        }
        settings.markLoginItemConfigured()
    }

    private func apply(_ change: AppSettings.Change) {
        switch change {
        case .excludedApps:
            watcher?.policy = settings.privacyPolicy
        case .retention:
            scheduler?.period = settings.retention
        case .hotKey:
            hotKey?.unregister()
            hotKey = nil
            hotKeyLine.isHidden = true
            showItem.title = localized("Show Clipboard History (\(hotKeyName))")
            registerHotKey()
        case .soundEffects:
            break  // SoundPlayer 每次播放前都會讀設定
        case .updateChannel:
            break  // Updater 自己會重新檢查
        }
    }

    /// 完整版本號（含 `-beta.1` 這種預先發行標記），Sparkle 也拿它跟 appcast 比。
    /// bundle.sh 寫在 CFBundleVersion；直接跑執行檔時沒有。
    private static var appVersion: String? {
        Bundle.main.infoDictionary?["CFBundleVersion"] as? String
    }

    private var combo: KeyCombo { settings.hotKey }
    private var hotKeyName: String { combo.displayName }

    private func registerHotKey() {
        do {
            hotKey = try HotKey(combo: combo) { [weak self] in self?.shelf?.toggle() }
            settingsModel?.hotKeyProblem = nil
        } catch {
            log.error("cannot register hotkey \(self.hotKeyName, privacy: .public): \(String(describing: error), privacy: .public)")
            hotKeyLine.title = localized("Couldn’t register \(hotKeyName). Another app may be using it (\(String(describing: error))).")
            hotKeyLine.isHidden = false
            settingsModel?.hotKeyProblem = localized("Couldn’t register \(hotKeyName). Another app may be using it; try a different shortcut.")
        }
        show(status: statusLine.title)
    }

    /// 等這個行程結束再重新打開 app：兩份同時跑的話，新的那份註冊不到快捷鍵。
    /// 剛結束的那一下 LaunchServices 還沒處理完，`open` 會失敗（-600），所以重試幾次。
    private func relaunch() {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/sh")
        process.arguments = ["-c", Self.relaunchScript, "relaunch", String(ProcessInfo.processInfo.processIdentifier), Bundle.main.bundlePath]
        do {
            try process.run()
            NSApp.terminate(nil)
        } catch {
            log.error("cannot relaunch: \(String(describing: error), privacy: .public)")
        }
    }

    private static let relaunchScript = #"""
        while kill -0 "$1" 2>/dev/null; do sleep 0.1; done
        for attempt in 1 2 3 4 5 6 7 8 9 10; do open "$2" && exit 0; sleep 0.5; done
        exit 1
        """#

    /// 在設定裡錄快捷鍵時先停掉全域快捷鍵，錄完（或取消）再恢復。錄到新的組合時 `apply(.hotKey)` 已經註冊好了。
    private func pauseHotKey(_ recording: Bool) {
        if recording {
            hotKey?.unregister()
            hotKey = nil
        } else if hotKey == nil {
            registerHotKey()
        }
    }

    @objc private func showShelf() {
        shelf?.show()
    }

    @objc private func openSettings() {
        settingsWindow?.show()
    }

    private func openAccessibilitySettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") else { return }
        NSWorkspace.shared.open(url)
    }

    private func handle(_ outcome: CaptureOutcome) {
        switch outcome {
        case .stored(let result):
            log.notice("stored \(String(describing: result), privacy: .public)")
            lastLine.title = localized("Last saved: \(Date.now.formatted(Date.FormatStyle(date: .omitted, time: .shortened).locale(L10n.locale)))")
            refreshCount()
        case .clearedBack(let id):
            log.notice("cleared back clip \(id) after its source app cleared the pasteboard")
            refreshCount()
        case .rejected(.tooLarge(let bytes)):
            log.notice("dropped clip larger than limit: \(bytes) bytes")
        case .rejected(let reason):
            log.debug("ignored clip: \(String(describing: reason), privacy: .public)")
        case .failed(let message):
            log.error("failed to store clip: \(message, privacy: .public)")
        }
    }

    private func refreshCount() {
        guard let store else { return }
        Task {
            let count = (try? await store.count()) ?? 0
            show(status: localized("\(count) items in history"))
        }
    }

    /// 有新版本時：選單最上面多一行，選單列圖示加小點。
    private func refreshUpdateItem() {
        if let version = updates.pendingVersion {
            updateItem.title = localized("Update to Version \(version)…")
            updateItem.isHidden = false
        } else {
            updateItem.isHidden = true
        }
        show(status: statusLine.title)
    }

    @objc private func openGitHub() {
        NSWorkspace.shared.open(ProjectLinks.home)
    }

    /// 手動檢查與「更新到 X 版…」都交給 Sparkle 的視窗。
    @objc private func checkForUpdates() {
        updates.checkForUpdates()
    }

    private func setUpStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        let menu = NSMenu()
        showItem.title = localized("Show Clipboard History (\(hotKeyName))")
        showItem.action = #selector(showShelf)
        showItem.target = self
        updateItem.action = #selector(checkForUpdates)
        updateItem.target = self
        updateItem.image = NSImage(systemSymbolName: "arrow.down.circle.fill", accessibilityDescription: nil)
        updateItem.isHidden = true
        menu.addItem(updateItem)
        menu.addItem(showItem)
        let settingsItem = NSMenuItem(title: localized("Settings…"), action: #selector(openSettings), keyEquivalent: ",")
        settingsItem.target = self
        menu.addItem(settingsItem)
        menu.addItem(.separator())
        for line in [hotKeyLine, corruptionLine] {
            line.isHidden = true
            menu.addItem(line)
        }
        menu.addItem(statusLine)
        menu.addItem(lastLine)
        menu.addItem(.separator())
        let checkItem = NSMenuItem(title: localized("Check for Updates…"), action: #selector(checkForUpdates), keyEquivalent: "")
        checkItem.target = self
        menu.addItem(checkItem)
        let starItem = NSMenuItem(title: localized("Star on GitHub"), action: #selector(openGitHub), keyEquivalent: "")
        starItem.target = self
        starItem.image = NSImage(systemSymbolName: "star", accessibilityDescription: nil)
        menu.addItem(starItem)
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: localized("Quit oh-my-clipboard"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        item.menu = menu
        statusItem = item
        show(status: statusLine.title)
    }

    /// 平常是自己畫的卡片圖示；有警告（或 `alert`）時換成三角形警告符號。
    private func show(status: String, alert: Bool = false) {
        let warning = [hotKeyLine, corruptionLine].first { !$0.isHidden }?.title
        let description = warning ?? status
        statusItem?.button?.image = warning == nil && !alert
            ? StatusBarIcon.image(accessibilityDescription: description, badge: updates.pendingVersion != nil)
            : NSImage(systemSymbolName: "exclamationmark.triangle", accessibilityDescription: description)
        statusItem?.button?.toolTip = description
        statusLine.title = status
    }

}

/// e2e 用的登入項目：永遠是關的，也不會動系統設定。
private final class DisabledLoginItem: LoginItem {
    var status: LoginItemStatus { .disabled }
    func setEnabled(_: Bool) throws {}
}
