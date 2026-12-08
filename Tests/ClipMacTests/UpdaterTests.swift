import Foundation
import Testing
@testable import ClipMac

struct SemanticVersionComparatorTests {
    private let comparator = SemanticVersionComparator()

    /// Sparkle 拿 appcast 的 sparkle:version 跟 app 的 CFBundleVersion 比；兩邊都是完整版本號。
    @Test func ordersReleasesLikeTheReleaseGuide() {
        let ordered = ["0.1.0", "0.2.0-alpha", "0.2.0-beta", "0.2.0-beta.2", "0.2.0-rc.1", "0.2.0", "0.10.0"]
        for (lower, higher) in zip(ordered, ordered.dropFirst()) {
            #expect(comparator.compareVersion(lower, toVersion: higher) == .orderedAscending, "\(lower) < \(higher)")
            #expect(comparator.compareVersion(higher, toVersion: lower) == .orderedDescending, "\(higher) > \(lower)")
        }
        #expect(comparator.compareVersion("0.2.0", toVersion: "0.2.0") == .orderedSame)
    }

    @Test func unreadableVersionsFallBackToSparklesComparator() {
        #expect(comparator.compareVersion("1.0 build 7", toVersion: "1.0 build 8") == .orderedAscending)
    }
}

struct UpdaterTests {
    private func makeUpdater() -> (Updater, AppSettings) {
        let defaults = UserDefaults(suiteName: "UpdaterTests-\(UUID().uuidString)")!
        let settings = AppSettings(defaults: defaults)
        // 沒有版本號 = 開發版，不建立 Sparkle，只測自己的狀態。
        return (Updater(settings: settings, currentVersion: nil), settings)
    }

    @Test func betaChannelOnlyWhenPrereleasesAreOn() {
        let (updater, settings) = makeUpdater()
        #expect(updater.allowedChannels.isEmpty)
        settings.setReceivesPrereleases(true)
        #expect(updater.allowedChannels == ["beta"])
    }

    @Test func foundUpdateStaysPendingUntilACheckFindsNothing() {
        let (updater, _) = makeUpdater()
        var changes = 0
        updater.onChange = { changes += 1 }
        updater.found(version: "0.2.0")
        #expect(updater.pendingVersion == "0.2.0")
        updater.dismissed()  // 「稍後提醒」：小點留著
        #expect(updater.pendingVersion == "0.2.0")
        updater.foundNothing()
        #expect(updater.pendingVersion == nil)
        #expect(changes == 2)
    }

    @Test func skippingClearsThePendingUpdate() {
        let (updater, _) = makeUpdater()
        updater.found(version: "0.2.0")
        updater.skipped()
        #expect(updater.pendingVersion == nil)
    }

    @Test func turningOffPrereleasesDropsAPendingBeta() {
        let (updater, settings) = makeUpdater()
        settings.setReceivesPrereleases(true)
        updater.found(version: "0.2.0-beta.1")
        settings.setReceivesPrereleases(false)
        #expect(updater.pendingVersion == nil)

        updater.found(version: "0.2.0")
        settings.setReceivesPrereleases(true)
        settings.setReceivesPrereleases(false)
        #expect(updater.pendingVersion == "0.2.0", "正式版不受影響")
    }

    @Test func developmentBuildsCannotCheck() {
        let (updater, _) = makeUpdater()
        #expect(!updater.isAvailable)
    }
}
