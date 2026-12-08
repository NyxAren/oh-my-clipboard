import Testing
@testable import ClipMac

struct AccessibilityMonitorTests {
    /// 測試用的可變權限狀態。
    private final class Flag {
        var value: Bool
        init(_ value: Bool) { self.value = value }
    }

    @Test func startsWithCurrentValue() {
        let monitor = AccessibilityMonitor(isTrusted: { true })
        #expect(monitor.isTrusted)
    }

    @Test func pollRefreshesValue() {
        let flag = Flag(false)
        let monitor = AccessibilityMonitor(isTrusted: { flag.value })
        #expect(!monitor.isTrusted)
        flag.value = true
        monitor.poll()
        #expect(monitor.isTrusted)
    }

    @Test func onChangeFiresOnlyWhenValueChanges() {
        let flag = Flag(false)
        let monitor = AccessibilityMonitor(isTrusted: { flag.value })
        var seen: [Bool] = []
        monitor.onChange = { seen.append($0) }
        monitor.poll()
        monitor.poll()
        #expect(seen.isEmpty, "值沒變就不通知")
        flag.value = true
        monitor.poll()
        monitor.poll()
        flag.value = false
        monitor.poll()
        #expect(seen == [true, false])
    }

    @Test func startingPollingRefreshesImmediately() {
        let flag = Flag(false)
        let monitor = AccessibilityMonitor(isTrusted: { flag.value })
        flag.value = true
        monitor.setPolling(true, for: ObjectIdentifier(flag))
        #expect(monitor.isTrusted, "開始輪詢時先刷新一次")
        monitor.setPolling(false, for: ObjectIdentifier(flag))
    }

    @Test func pollsWhileAnyClientNeedsIt() {
        let monitor = AccessibilityMonitor(isTrusted: { true })
        let a = Flag(true), b = Flag(true)
        #expect(!monitor.isPolling)
        monitor.setPolling(true, for: ObjectIdentifier(a))
        #expect(monitor.isPolling)
        monitor.setPolling(true, for: ObjectIdentifier(a))
        monitor.setPolling(true, for: ObjectIdentifier(b))
        #expect(monitor.isPolling)
        monitor.setPolling(false, for: ObjectIdentifier(a))
        #expect(monitor.isPolling, "還有一個在用就繼續")
        monitor.setPolling(false, for: ObjectIdentifier(b))
        #expect(!monitor.isPolling, "最後一個走了才停")
    }

    @Test func removingUnknownClientIsNoOp() {
        let monitor = AccessibilityMonitor(isTrusted: { true })
        let a = Flag(true), stranger = Flag(true)
        monitor.setPolling(false, for: ObjectIdentifier(stranger))
        #expect(!monitor.isPolling)
        monitor.setPolling(true, for: ObjectIdentifier(a))
        monitor.setPolling(false, for: ObjectIdentifier(stranger))
        #expect(monitor.isPolling)
        monitor.setPolling(false, for: ObjectIdentifier(a))
    }
}
