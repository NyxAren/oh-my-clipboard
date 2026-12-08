import ServiceManagement

public enum LoginItemStatus: Equatable, Sendable {
    case enabled, disabled
    /// 已註冊，但使用者還沒到「系統設定 › 一般 › 登入項目」允許。
    case requiresApproval
}

/// 登入時自動啟動；測試與 e2e 換成假的，免得真的改到系統的登入項目。
public protocol LoginItem: AnyObject {
    var status: LoginItemStatus { get }
    func setEnabled(_ enabled: Bool) throws
}

/// 把 app 本身註冊成登入項目（macOS 13 起的 `SMAppService`，不需要另外的 helper）。
public final class MainAppLoginItem: LoginItem {
    public init() {}

    public var status: LoginItemStatus {
        switch SMAppService.mainApp.status {
        case .enabled: .enabled
        case .requiresApproval: .requiresApproval
        default: .disabled
        }
    }

    public func setEnabled(_ enabled: Bool) throws {
        if enabled {
            try SMAppService.mainApp.register()
        } else {
            try SMAppService.mainApp.unregister()
        }
    }
}
