import Foundation

/// 專案在 GitHub 上的位置；repo 改名時只要改這裡。
nonisolated public enum ProjectLinks {
    public static let repository = "NyxAren/oh-my-clipboard"
    public static let home = URL(string: "https://github.com/\(repository)")!
    public static let releases = URL(string: "https://github.com/\(repository)/releases")!
    public static let issues = URL(string: "https://github.com/\(repository)/issues")!
}

/// `1.2.3`、`v1.2.3`，或預先發行版 `v1.2.3-beta.1`；少寫的段落當成 0（`1.0` 等於 `1.0.0`）。
/// 比大小照 semver：同一版的預先發行版比正式版小，`-` 後面的識別字逐段比，數字段比數字。
/// `+` 後面的建置資訊不影響版本。
nonisolated public struct AppVersion: Comparable, CustomStringConvertible, Sendable {
    let components: [Int]
    /// `-` 後面以點分隔的識別字；空的就是正式版。
    let prerelease: [String]

    public init?(_ string: String) {
        var text = Substring(string)
        if text.hasPrefix("v") { text = text.dropFirst() }
        if let plus = text.firstIndex(of: "+") { text = text[..<plus] }
        var core = text, identifiers: [String] = []
        if let dash = text.firstIndex(of: "-") {
            core = text[..<dash]
            identifiers = text[text.index(after: dash)...].split(separator: ".", omittingEmptySubsequences: false).map(String.init)
            guard identifiers.allSatisfy(Self.isIdentifier) else { return nil }
        }
        let parts = core.split(separator: ".", omittingEmptySubsequences: false).map { Self.number(String($0)) }
        guard parts.allSatisfy({ $0 != nil }) else { return nil }
        components = parts.map { $0! }
        prerelease = identifiers
    }

    public var isPrerelease: Bool { !prerelease.isEmpty }

    public var description: String {
        components.map(String.init).joined(separator: ".") + (isPrerelease ? "-" + prerelease.joined(separator: ".") : "")
    }

    /// 只有數字的字串才算數字（`Int("+1")` 也會成功，不能直接用）。
    private static func number(_ text: String) -> Int? {
        guard !text.isEmpty, text.allSatisfy({ $0.isASCII && $0.isNumber }) else { return nil }
        return Int(text)
    }

    private static func isIdentifier(_ text: String) -> Bool {
        !text.isEmpty && text.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-") }
    }

    private func padded(to count: Int) -> [Int] {
        components + Array(repeating: 0, count: max(0, count - components.count))
    }

    public static func == (lhs: AppVersion, rhs: AppVersion) -> Bool {
        let count = max(lhs.components.count, rhs.components.count)
        return lhs.padded(to: count) == rhs.padded(to: count) && lhs.prerelease == rhs.prerelease
    }

    public static func < (lhs: AppVersion, rhs: AppVersion) -> Bool {
        let count = max(lhs.components.count, rhs.components.count)
        let left = lhs.padded(to: count), right = rhs.padded(to: count)
        if left != right { return left.lexicographicallyPrecedes(right) }
        switch (lhs.isPrerelease, rhs.isPrerelease) {
        case (false, _): return false
        case (true, false): return true
        case (true, true): return identifiersPrecede(lhs.prerelease, rhs.prerelease)
        }
    }

    /// 逐段比：數字段比數字、數字段比文字段小、文字段比字典序；前面都一樣時段數少的比較小。
    private static func identifiersPrecede(_ lhs: [String], _ rhs: [String]) -> Bool {
        for (left, right) in zip(lhs, rhs) where left != right {
            switch (number(left), number(right)) {
            case let (l?, r?): return l < r
            case (.some, nil): return true
            case (nil, .some): return false
            case (nil, nil): return left < right
            }
        }
        return lhs.count < rhs.count
    }
}
