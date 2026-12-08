import Foundation
import Testing
@testable import ClipCore

private let copiedAt = Date(timeIntervalSince1970: 1_000)

private func tracker(source: String? = "com.apple.Safari", sequence: Int = 5) -> ClearBackTracker {
    var tracker = ClearBackTracker()
    tracker.recordStored(id: 42, checksum: Data([1]), sourceBundleID: source, sequence: sequence, copiedAt: copiedAt)
    return tracker
}

struct ClearBackTrackerTests {
    @Test func clearRightAfterABrowserCopyDeletesIt() {
        var t = tracker()
        #expect(t.clearing(sequence: 6, at: copiedAt.addingTimeInterval(10))?.id == 42)
    }

    @Test func firesOnlyOnce() {
        var t = tracker()
        _ = t.clearing(sequence: 6, at: copiedAt)
        #expect(t.clearing(sequence: 7, at: copiedAt) == nil)
    }

    @Test func anotherChangeInBetweenKeepsIt() {
        var t = tracker()
        #expect(t.clearing(sequence: 7, at: copiedAt.addingTimeInterval(10)) == nil)
    }

    @Test(arguments: ["com.apple.Notes", nil] as [String?])
    func nonBrowserSourcesAreKept(source: String?) {
        var t = tracker(source: source)
        #expect(t.clearing(sequence: 6, at: copiedAt) == nil)
    }

    @Test func windowIsFiveMinutesPlusSlack() {
        var inside = tracker()
        #expect(inside.clearing(sequence: 6, at: copiedAt.addingTimeInterval(ClearBackTracker.window))?.id == 42)
        var outside = tracker()
        #expect(outside.clearing(sequence: 6, at: copiedAt.addingTimeInterval(ClearBackTracker.window + 1)) == nil)
        #expect(ClearBackTracker.window == 310)
    }

    @Test func resetForgetsTheLastCopy() {
        var t = tracker()
        t.reset()
        #expect(t.clearing(sequence: 6, at: copiedAt) == nil)
    }

    @Test(arguments: [
        "com.apple.Safari", "com.apple.SafariTechnologyPreview", "com.google.Chrome", "com.google.Chrome.canary",
        "company.thebrowser.Browser", "company.thebrowser.dia", "com.microsoft.edgemac", "com.brave.Browser",
        "org.mozilla.firefox", "org.mozilla.firefoxdeveloperedition", "com.vivaldi.Vivaldi",
        "com.operasoftware.Opera", "com.kagi.kagimacOS", "app.zen-browser.zen", "org.chromium.Chromium",
    ])
    func knowsTheCommonBrowsers(bundleID: String) {
        #expect(ClearBackTracker.browserBundleIDs.contains(bundleID))
    }
}
