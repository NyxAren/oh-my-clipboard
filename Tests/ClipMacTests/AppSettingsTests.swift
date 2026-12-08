import AppKit
import Carbon.HIToolbox
import ClipCore
import Foundation
import Testing
@testable import ClipMac

/// 每個測試一個獨立的 UserDefaults suite，結束時整個刪掉，不碰使用者的設定。
func withTestDefaults<T>(_ body: (UserDefaults) async throws -> T) async rethrows -> T {
    let name = "oh-my-clipboard-test-\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: name)!
    defer { defaults.removePersistentDomain(forName: name) }
    return try await body(defaults)
}

private let bear = ExcludedApp(bundleID: "net.shinyfrog.bear", name: "Bear")

struct AppSettingsTests {
    @Test func defaults() async {
        await withTestDefaults { defaults in
            let settings = AppSettings(defaults: defaults)
            #expect(settings.retention == .year)
            #expect(settings.excludedApps.isEmpty)
            #expect(settings.hotKey == .commandShiftV, "預設 ⌘⇧V")
            #expect(!settings.loginItemConfigured)
            #expect(!settings.hasShownWelcome, "預設還沒顯示過歡迎視窗")
            #expect(settings.soundEffectsEnabled, "預設開著音效")
            #expect(!settings.receivesPrereleases, "預設只收正式版")
        }
    }

    @Test func changesArePersisted() async {
        await withTestDefaults { defaults in
            let settings = AppSettings(defaults: defaults)
            settings.setRetention(.month)
            settings.addExcludedApp(bear)
            settings.setHotKey(KeyCombo(keyCode: kVK_ANSI_K, modifiers: controlKey | optionKey))
            settings.markLoginItemConfigured()
            settings.markWelcomeShown()
            settings.setSoundEffectsEnabled(false)
            settings.setReceivesPrereleases(true)

            let reloaded = AppSettings(defaults: defaults)
            #expect(reloaded.retention == .month)
            #expect(reloaded.excludedApps == [bear])
            #expect(reloaded.hotKey == KeyCombo(keyCode: kVK_ANSI_K, modifiers: controlKey | optionKey))
            #expect(reloaded.loginItemConfigured)
            #expect(reloaded.hasShownWelcome)
            #expect(!reloaded.soundEffectsEnabled)
            #expect(reloaded.receivesPrereleases)
        }
    }

    @Test func garbageFallsBackToDefaults() async {
        await withTestDefaults { defaults in
            defaults.set("fortnight", forKey: "RetentionPeriod")
            defaults.set(Data("nope".utf8), forKey: "ExcludedApps")
            let settings = AppSettings(defaults: defaults)
            #expect(settings.retention == .year)
            #expect(settings.excludedApps.isEmpty)
        }
    }

    @Test func unreadableHotKeyFallsBackToCommandShiftV() async {
        let garbage: [Any] = ["⌘V", ["keyCode": 9], ["keyCode": -1, "modifiers": 256], ["keyCode": 9, "modifiers": 1 << 30]]
        for value in garbage {
            await withTestDefaults { defaults in
                defaults.set(value, forKey: "HotKey")
                #expect(AppSettings(defaults: defaults).hotKey == .commandShiftV, "\(value)")
            }
        }
    }

    /// 舊版用「用 ⌘⇧V 叫出面板」開關；特地關掉的人保留 ⌃⌥⌘V，其他人都是 ⌘⇧V。
    @Test func migratesTheOldShortcutToggle() async {
        await withTestDefaults { defaults in
            defaults.set(false, forKey: "UseCommandShiftV")
            #expect(AppSettings(defaults: defaults).hotKey == .controlOptionCommandV)
        }
        await withTestDefaults { defaults in
            defaults.set(true, forKey: "UseCommandShiftV")
            #expect(AppSettings(defaults: defaults).hotKey == .commandShiftV)
        }
        await withTestDefaults { defaults in
            defaults.set(false, forKey: "UseCommandShiftV")
            let settings = AppSettings(defaults: defaults)
            settings.setHotKey(.commandShiftV)
            #expect(AppSettings(defaults: defaults).hotKey == .commandShiftV, "改過之後就以新的設定為準")
        }
    }

    @Test func excludedAppsAreUniqueAndRemovable() async {
        await withTestDefaults { defaults in
            let settings = AppSettings(defaults: defaults)
            settings.addExcludedApp(bear)
            settings.addExcludedApp(ExcludedApp(bundleID: bear.bundleID, name: "Bear 2"))
            #expect(settings.excludedApps == [bear])
            settings.removeExcludedApp(bundleID: bear.bundleID)
            #expect(settings.excludedApps.isEmpty)
        }
    }

    @Test func privacyPolicyAddsUserAppsToTheBuiltInList() async {
        await withTestDefaults { defaults in
            let settings = AppSettings(defaults: defaults)
            settings.addExcludedApp(bear)
            let ids = settings.privacyPolicy.excludedBundleIDs
            #expect(ids.contains(bear.bundleID))
            #expect(ids.isSuperset(of: PrivacyPolicy.defaultExcludedBundleIDs))
        }
    }

    @Test func notifiesChanges() async {
        await withTestDefaults { defaults in
            let settings = AppSettings(defaults: defaults)
            var changes: [AppSettings.Change] = []
            settings.onChange { changes.append($0) }
            settings.setRetention(.week)
            settings.setRetention(.week)  // 沒變，不通知
            settings.addExcludedApp(bear)
            settings.setHotKey(.controlOptionCommandV)
            settings.setHotKey(.controlOptionCommandV)  // 沒變，不通知
            settings.setReceivesPrereleases(true)
            settings.setReceivesPrereleases(true)  // 沒變，不通知
            #expect(changes == [.retention, .excludedApps, .hotKey, .updateChannel])
        }
    }
}
