import Foundation

public enum LaunchOptionsError: Error, Equatable, Sendable {
    case missingValue(String)
    case invalidLimit(String)
    case unknownOption(String)
    /// 只有搭配 `--dump` 才有意義的參數。
    case dumpOnly(String)
    /// `--watch-pasteboard` 一定要搭配 `--db`：看私有剪貼簿的測試絕對不能寫進使用者真正的歷史。
    case watchRequiresDatabase
}

/// app 執行檔的命令列參數。平常不帶參數，直接當選單列 app 跑；
/// `--dump` 印出最近的項目後結束（debug 用）；`--db`、`--watch-pasteboard` 給端到端測試用，
/// 讓測試只碰暫存 DB 與具名的私有剪貼簿，不碰使用者真正的剪貼簿和歷史。
public struct LaunchOptions: Equatable, Sendable {
    public enum Mode: Equatable, Sendable {
        case app
        case dump(query: String, limit: Int)
    }

    public static let defaultDumpLimit = 50

    public var mode: Mode
    public var databasePath: String?
    public var pasteboardName: String?

    public init(mode: Mode = .app, databasePath: String? = nil, pasteboardName: String? = nil) {
        self.mode = mode
        self.databasePath = databasePath
        self.pasteboardName = pasteboardName
    }

    public static func defaultDatabaseURL(applicationSupport: URL) -> URL {
        applicationSupport
            .appending(path: "OhMyClipboard", directoryHint: .isDirectory)
            .appending(path: "clips.sqlite", directoryHint: .notDirectory)
    }

    public static func parse(_ arguments: [String]) throws(LaunchOptionsError) -> LaunchOptions {
        var options = LaunchOptions()
        var dump = false
        var query = ""
        var limit: Int?
        var queryOrLimitFlag: String?

        var remaining = arguments[...]
        func value(for flag: String) throws(LaunchOptionsError) -> String {
            guard let next = remaining.popFirst() else { throw .missingValue(flag) }
            return next
        }

        while let argument = remaining.popFirst() {
            switch argument {
            case "--dump":
                dump = true
            case "--db":
                options.databasePath = try value(for: argument)
            case "--watch-pasteboard":
                options.pasteboardName = try value(for: argument)
            case "--query":
                query = try value(for: argument)
                queryOrLimitFlag = queryOrLimitFlag ?? argument
            case "--limit":
                let text = try value(for: argument)
                guard let number = Int(text), number > 0 else { throw .invalidLimit(text) }
                limit = number
                queryOrLimitFlag = queryOrLimitFlag ?? argument
            case _ where argument.hasPrefix("-psn_"):
                continue
            case _ where argument.hasPrefix("-") && !argument.hasPrefix("--"):
                // NSUserDefaults 的 `-Key value`：連同後面的值一起略過。
                if let next = remaining.first, !next.hasPrefix("-") { remaining.removeFirst() }
            default:
                throw .unknownOption(argument)
            }
        }

        if dump {
            options.mode = .dump(query: query, limit: limit ?? defaultDumpLimit)
        } else if let flag = queryOrLimitFlag {
            throw .dumpOnly(flag)
        }
        if options.pasteboardName != nil && options.databasePath == nil { throw .watchRequiresDatabase }
        return options
    }
}
