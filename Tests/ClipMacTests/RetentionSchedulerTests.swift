import ClipCore
import Foundation
import Testing
@testable import ClipMac

private let now = Date(timeIntervalSince1970: 1_800_000_000)
private let day: TimeInterval = 86_400

private func makeStore(ages: [TimeInterval]) async throws -> ClipStore {
    let store = try ClipStore(path: ":memory:")
    for (offset, age) in ages.enumerated() {
        _ = try await store.upsert(makeClip("clip \(offset)", at: now.timeIntervalSince1970 - age))
    }
    return store
}

struct RetentionSchedulerTests {
    @Test func deletesWhatIsOlderThanThePeriod() async throws {
        let store = try await makeStore(ages: [0, 2 * day, 10 * day])
        let scheduler = RetentionScheduler(store: store, period: .week, now: { now })
        #expect(await scheduler.runNow() == 1)
        #expect(try await store.count() == 2)
    }

    @Test func foreverNeverDeletes() async throws {
        let store = try await makeStore(ages: [0, 5_000 * day])
        let scheduler = RetentionScheduler(store: store, period: .forever, now: { now })
        #expect(await scheduler.runNow() == 0)
        #expect(try await store.count() == 2)
    }

    @Test func periodCanChange() async throws {
        let store = try await makeStore(ages: [0, 2 * day])
        let scheduler = RetentionScheduler(store: store, period: .week, now: { now })
        scheduler.period = .day
        #expect(await scheduler.runNow() == 1)
    }

    @Test func startRunsRightAway() async throws {
        let store = try await makeStore(ages: [0, 10 * day])
        let scheduler = RetentionScheduler(store: store, period: .week, now: { now }, interval: .seconds(3_600))
        scheduler.start()
        defer { scheduler.stop() }
        let deadline = ContinuousClock.now + .seconds(2)
        while try await store.count() == 2 && ContinuousClock.now < deadline { try await Task.sleep(for: .milliseconds(10)) }
        #expect(try await store.count() == 1)
    }
}
