import AppKit
import Carbon.HIToolbox
import ClipCore

/// watcher 需要向系統詢問的事；測試換成假的。
public struct WatcherEnvironment {
    public var isSecureInputEnabled: () -> Bool
    public var frontmostApplication: () -> ClipSource?
    /// 由 bundle id 查 app 顯示名稱（剪貼簿上宣告的來源只有 bundle id）。
    public var applicationName: (String) -> String?

    public init(
        isSecureInputEnabled: @escaping () -> Bool,
        frontmostApplication: @escaping () -> ClipSource?,
        applicationName: @escaping (String) -> String?
    ) {
        self.isSecureInputEnabled = isSecureInputEnabled
        self.frontmostApplication = frontmostApplication
        self.applicationName = applicationName
    }

    public static let live = WatcherEnvironment(
        isSecureInputEnabled: { IsSecureEventInputEnabled() },
        frontmostApplication: {
            NSWorkspace.shared.frontmostApplication.map { ClipSource(bundleID: $0.bundleIdentifier, appName: $0.localizedName) }
        },
        applicationName: { bundleID in
            if let running = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).first?.localizedName {
                return running
            }
            guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else { return nil }
            return FileManager.default.displayName(atPath: url.path).replacing(/\.app$/, with: "")
        }
    )
}

/// 一次擷取到的剪貼簿內容，還沒分類。剪貼簿被清空時 `representations` 是空的。
public struct CapturedPasteboard: Equatable, Sendable {
    public let representations: [Representation]
    public let source: ClipSource?
    public let copiedAt: Date
    /// watcher 看過的第幾次剪貼簿變更（從 1 起算，略過的也算）；兩筆相差 1 代表中間沒有別的變更。
    public let sequence: Int

    public init(representations: [Representation], source: ClipSource?, copiedAt: Date, sequence: Int = 0) {
        self.representations = representations
        self.source = source
        self.copiedAt = copiedAt
        self.sequence = sequence
    }
}

public enum PollResult: Equatable {
    case unchanged
    /// 第一次看到這個 changeCount：先等下一輪，讓來源 app 把所有類型（包括隱私標記）寫完。
    case settling
    case selfWrite
    case secureInput
    case skipped(PrivacyPolicy.SkipReason)
    case captured(CapturedPasteboard)
}

extension PollResult {
    /// 隱私規則或 secure input 擋下的（給留存 log 用）。
    var isSkip: Bool {
        switch self {
        case .skipped, .secureInput: true
        default: false
        }
    }
}

/// 輪詢剪貼簿的 changeCount。
public final class PasteboardWatcher {
    private let pasteboard: NSPasteboard
    /// 設定裡的排除名單改了就換掉，下一次變更立即生效。
    public var policy: PrivacyPolicy
    private let environment: WatcherEnvironment
    private let selfWriteChangeCount: () -> Int?
    private var lastChangeCount: Int
    /// 看過幾次新的 changeCount，當作 `CapturedPasteboard.sequence`。
    private(set) var changesSeen = 0
    /// 看過一次、正在等它穩定的 changeCount，以及當時的前景 app。
    private var pending: (changeCount: Int, frontmost: ClipSource?)?
    private var loop: Task<Void, Never>?

    /// 啟動當下剪貼簿上已經有的內容不算新的複製，不擷取。
    public init(
        pasteboard: NSPasteboard = .general,
        policy: PrivacyPolicy,
        environment: WatcherEnvironment = .live,
        selfWriteChangeCount: @escaping () -> Int?
    ) {
        self.pasteboard = pasteboard
        self.policy = policy
        self.environment = environment
        self.selfWriteChangeCount = selfWriteChangeCount
        lastChangeCount = pasteboard.changeCount
    }

    /// 新的 changeCount 要連續兩輪都一樣才讀：寫入剪貼簿常是好幾次呼叫，
    /// 隱私標記可能在同一個 changeCount 底下才補上。
    public func poll(now: Date = .now) -> PollResult {
        let changeCount = pasteboard.changeCount
        guard changeCount != lastChangeCount else { return .unchanged }
        guard let pending, pending.changeCount == changeCount else { return firstSighting(of: changeCount) }
        // 不管這次記不記，都算看過了。
        lastChangeCount = changeCount
        self.pending = nil

        let source = PasteboardCodec.declaredSource(of: pasteboard)
            .map { ClipSource(bundleID: $0, appName: environment.applicationName($0)) }
            ?? pending.frontmost
        // 先只看類型做隱私判斷，通過了才讀資料。
        if case .skip(let reason) = policy.decide(types: PasteboardCodec.types(of: pasteboard), source: source) {
            return .skipped(reason)
        }

        let representations = PasteboardCodec.read(pasteboard)
        // 讀到一半內容被換掉：讀到的可能混了兩次複製，丟掉，等新內容穩定。
        guard pasteboard.changeCount == changeCount else { return firstSighting(of: pasteboard.changeCount) }
        // 讀取期間才補上的標記（types 沒變 changeCount）也要擋。
        let typesNow = PasteboardCodec.types(of: pasteboard) + representations.map(\.uti)
        if let marker = typesNow.first(where: PrivacyPolicy.markerTypes.contains) {
            return .skipped(.markedType(marker))
        }
        // 一個類型都讀不到（剪貼簿被清空）也照樣交出去，由 pipeline 判斷要不要回頭刪掉上一筆。
        return .captured(CapturedPasteboard(representations: representations, source: source, copiedAt: now, sequence: changesSeen))
    }

    /// 自寫保護和 secure input 以複製當下為準，所以第一次看到就判斷；前景 app 也在這時記下，
    /// 複製完馬上切走也不會記錯來源。
    private func firstSighting(of changeCount: Int) -> PollResult {
        changesSeen += 1
        pending = nil
        if changeCount == selfWriteChangeCount() {
            lastChangeCount = changeCount
            return .selfWrite
        }
        // secure input 期間複製的密碼直接算看過，事後也不會被補記。
        if environment.isSecureInputEnabled() {
            lastChangeCount = changeCount
            return .secureInput
        }
        pending = (changeCount, environment.frontmostApplication())
        return .settling
    }

    public func start(
        interval: Duration = .milliseconds(300),
        tolerance: Duration = .milliseconds(100),
        onCapture: @escaping (CapturedPasteboard) -> Void,
        onSkip: @escaping (PollResult) -> Void = { _ in }
    ) {
        loop?.cancel()
        loop = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: interval, tolerance: tolerance)
                guard !Task.isCancelled, let self else { return }
                switch self.poll() {
                case .captured(let captured): onCapture(captured)
                case let skipped where skipped.isSkip: onSkip(skipped)
                default: break
                }
            }
        }
    }

    public func stop() {
        loop?.cancel()
        loop = nil
    }
}
