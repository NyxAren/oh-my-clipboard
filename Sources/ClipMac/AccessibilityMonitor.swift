import ApplicationServices
import Foundation
import Observation

/// 追蹤「輔助使用」權限。系統不會通知權限變化，所以只在需要看的時候（歡迎、設定視窗開著）輪詢。
@Observable
public final class AccessibilityMonitor {
    public private(set) var isTrusted: Bool
    /// 權限狀態真的變了才呼叫，參數是新的值。
    @ObservationIgnored public var onChange: ((Bool) -> Void)?

    @ObservationIgnored private let check: () -> Bool
    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var clients: Set<ObjectIdentifier> = []

    public init(isTrusted check: @escaping () -> Bool = { AXIsProcessTrusted() }) {
        self.check = check
        isTrusted = check()
    }

    /// 重新讀一次權限；有變才通知。
    public func poll() {
        let value = check()
        guard value != isTrusted else { return }
        isTrusted = value
        onChange?(value)
    }

    /// 輪詢中（至少有一個使用者需要）。
    public var isPolling: Bool { timer != nil }

    /// 登記或取消某個使用者（例如一個視窗）對輪詢的需求；有人需要就輪詢，沒人需要就停。
    /// 第一個使用者登記時先刷新一次。
    public func setPolling(_ needed: Bool, for client: ObjectIdentifier) {
        if needed {
            clients.insert(client)
        } else {
            clients.remove(client)
        }
        if clients.isEmpty {
            timer?.invalidate()
            timer = nil
        } else if timer == nil {
            poll()
            timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated { self?.poll() }
            }
        }
    }
}
