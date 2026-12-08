import ClipCore
import Foundation
import os

/// 刪除超過保留期限的歷史：啟動時跑一次，之後每 24 小時一次。永久保留時不碰資料庫。
public final class RetentionScheduler {
    /// 設定改了就換掉；下一輪照新的期限算。
    public var period: RetentionPeriod

    private let store: ClipStore
    private let now: () -> Date
    private let calendar: Calendar
    private let interval: Duration
    private let log = Logger(subsystem: "com.ohmyclipboard.OhMyClipboard", category: "retention")
    private var loop: Task<Void, Never>?

    public init(
        store: ClipStore, period: RetentionPeriod, now: @escaping () -> Date = { .now },
        calendar: Calendar = .current, interval: Duration = .seconds(86_400)
    ) {
        self.store = store
        self.period = period
        self.now = now
        self.calendar = calendar
        self.interval = interval
    }

    /// 回傳刪了幾筆。
    @discardableResult
    public func runNow() async -> Int {
        guard let cutoff = period.cutoff(before: now(), calendar: calendar) else { return 0 }
        do {
            let deleted = try await store.deleteItems(copiedBefore: cutoff)
            if deleted > 0 { log.notice("deleted \(deleted) clips older than \(self.period.rawValue, privacy: .public)") }
            return deleted
        } catch {
            log.error("retention cleanup failed: \(error, privacy: .public)")
            return 0
        }
    }

    /// Task.sleep 用的是 ContinuousClock，電腦睡眠的時間也算在內。
    public func start() {
        loop?.cancel()
        loop = Task { [weak self, interval] in
            while !Task.isCancelled {
                await self?.runNow()
                do { try await Task.sleep(for: interval) } catch { return }
            }
        }
    }

    public func stop() {
        loop?.cancel()
        loop = nil
    }
}
