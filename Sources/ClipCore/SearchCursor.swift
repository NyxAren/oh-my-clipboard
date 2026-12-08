import Foundation

/// keyset 分頁的游標：上一頁最後一筆的排序鍵。
public struct SearchCursor: Equatable, Sendable {
    public let lastCopiedAt: Date
    public let id: Int64

    public init(lastCopiedAt: Date, id: Int64) {
        self.lastCopiedAt = lastCopiedAt
        self.id = id
    }

    public init(_ item: ClipItem) {
        self.init(lastCopiedAt: item.lastCopiedAt, id: item.id)
    }
}
