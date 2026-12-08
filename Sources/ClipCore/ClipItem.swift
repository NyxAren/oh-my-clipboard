import Foundation

public enum ClipKind: String, CaseIterable, Sendable {
    case text, rich, link, image, file
}

/// 剪貼簿上的一種資料格式；`pbIndex` 是第幾個 NSPasteboardItem（多選檔案時會有好幾個）。
public struct Representation: Equatable, Sendable {
    public let pbIndex: Int
    public let uti: String
    public let data: Data

    public init(pbIndex: Int, uti: String, data: Data) {
        self.pbIndex = pbIndex
        self.uti = uti
        self.data = data
    }
}

/// 擷取到、準備寫入資料庫的一筆內容。`searchText` 給原文即可，存檔時才 fold 與截斷。
public struct NewClip: Sendable {
    public let kind: ClipKind
    public let checksum: Data
    public let title: String
    public let searchText: String
    public let sourceBundleID: String?
    public let sourceAppName: String?
    public let copiedAt: Date
    public let representations: [Representation]
    public let thumbnail: Data?

    public init(
        kind: ClipKind,
        checksum: Data,
        title: String,
        searchText: String,
        sourceBundleID: String?,
        sourceAppName: String?,
        copiedAt: Date,
        representations: [Representation],
        thumbnail: Data?
    ) {
        self.kind = kind
        self.checksum = checksum
        self.title = title
        self.searchText = searchText
        self.sourceBundleID = sourceBundleID
        self.sourceAppName = sourceAppName
        self.copiedAt = copiedAt
        self.representations = representations
        self.thumbnail = thumbnail
    }

    public var byteSize: Int {
        representations.reduce(0) { $0 + $1.data.count }
    }
}

/// 列表上顯示的一筆項目，不含原始資料（要貼上時再用 `representations(of:)` 取）。
public struct ClipItem: Equatable, Identifiable, Sendable {
    public let id: Int64
    public let kind: ClipKind
    public let title: String
    public let sourceBundleID: String?
    public let sourceAppName: String?
    public let createdAt: Date
    public let lastCopiedAt: Date
    public let copyCount: Int
    public let byteSize: Int
    public let thumbnail: Data?
    /// search_text 的字元數；文字類就是內容的字數，卡片底部顯示用。
    public let textLength: Int

    public init(
        id: Int64, kind: ClipKind, title: String, sourceBundleID: String?, sourceAppName: String?,
        createdAt: Date, lastCopiedAt: Date, copyCount: Int, byteSize: Int, thumbnail: Data?, textLength: Int = 0
    ) {
        self.id = id
        self.kind = kind
        self.title = title
        self.sourceBundleID = sourceBundleID
        self.sourceAppName = sourceAppName
        self.createdAt = createdAt
        self.lastCopiedAt = lastCopiedAt
        self.copyCount = copyCount
        self.byteSize = byteSize
        self.thumbnail = thumbnail
        self.textLength = textLength
    }
}

public enum UpsertResult: Equatable, Sendable {
    case inserted(Int64)
    case bumped(Int64)

    public var id: Int64 {
        switch self {
        case .inserted(let id), .bumped(let id): id
        }
    }
}

/// 從資料庫拿出來的一整筆（面板刪除後可以 ⌘Z 放回去）。
public struct DeletedClip: Equatable, Sendable {
    public let item: ClipItem
    let checksum: Data
    /// 已經 fold 過的 search_text，放回時直接寫回。
    let searchText: String
    public let representations: [Representation]

    /// 復原堆疊用來估記憶體。
    public var byteSize: Int { representations.reduce(0) { $0 + $1.data.count } }
}
