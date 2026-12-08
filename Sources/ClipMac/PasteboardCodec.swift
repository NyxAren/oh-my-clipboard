import AppKit
import ClipCore

/// NSPasteboard ↔ `[Representation]`：讀出每個 item 的每個類型，貼回時照原本的 item 與類型順序寫回。
public enum PasteboardCodec {
    /// 寫入剪貼簿的 app 自己宣告的來源 bundle id（nspasteboard.org 慣例）。
    public static let sourceType = NSPasteboard.PasteboardType("org.nspasteboard.source")

    /// file promise 只是「之後會給檔案」的約定，資料本身沒有意義，也貼不回去。
    static let promiseTypePrefixes = ["com.apple.pasteboard.promised-", "com.apple.NSFilePromise"]
    static let promiseTypes: Set<String> = ["Apple files promise pasteboard type", "NSPromiseContentsPboardType"]

    /// 剪貼簿上出現的所有類型；只看類型、不讀資料，給隱私判斷在讀資料前使用。
    public static func types(of pasteboard: NSPasteboard) -> Set<String> {
        var types = Set((pasteboard.types ?? []).map(\.rawValue))
        for item in pasteboard.pasteboardItems ?? [] {
            types.formUnion(item.types.map(\.rawValue))
        }
        return types
    }

    public static func declaredSource(of pasteboard: NSPasteboard) -> String? {
        guard let value = pasteboard.string(forType: sourceType)?.trimmingCharacters(in: .whitespacesAndNewlines),
              !value.isEmpty else { return nil }
        return value
    }

    /// 依序讀出所有 item 的所有類型。略過 file promise，以及 `data(forType:)` 回傳 nil 的類型。
    public static func read(_ pasteboard: NSPasteboard) -> [Representation] {
        var representations: [Representation] = []
        for (index, item) in (pasteboard.pasteboardItems ?? []).enumerated() {
            for type in item.types where !isPromise(type.rawValue) {
                guard let data = item.data(forType: type) else { continue }
                representations.append(Representation(pbIndex: index, uti: type.rawValue, data: data))
            }
        }
        return representations
    }

    /// 清空剪貼簿後寫入，回傳寫入後的 changeCount（給自寫保護）。
    /// `plainTextOnly` 只寫純文字；這筆沒有文字時（例如圖片）照原樣全部寫入。
    @discardableResult
    public static func write(_ representations: [Representation], to pasteboard: NSPasteboard, plainTextOnly: Bool = false) -> Int {
        let firstIndex = representations.first?.pbIndex
        let text = plainTextOnly
            ? ClipBuilder.plainText(in: representations.filter { $0.pbIndex == firstIndex })
            : nil

        let items: [NSPasteboardItem]
        if let text {
            let item = NSPasteboardItem()
            item.setString(text, forType: .string)
            items = [item]
        } else {
            items = grouped(representations).map { group in
                let item = NSPasteboardItem()
                for representation in group {
                    item.setData(representation.data, forType: NSPasteboard.PasteboardType(representation.uti))
                }
                return item
            }
        }
        pasteboard.clearContents()
        pasteboard.writeObjects(items)
        return pasteboard.changeCount
    }

    static func isPromise(_ type: String) -> Bool {
        promiseTypes.contains(type) || promiseTypePrefixes.contains { type.hasPrefix($0) }
    }

    /// 依 pbIndex 第一次出現的順序分組，組內保持原本的類型順序。
    private static func grouped(_ representations: [Representation]) -> [[Representation]] {
        var order: [Int] = []
        var groups: [Int: [Representation]] = [:]
        for representation in representations {
            if groups[representation.pbIndex] == nil { order.append(representation.pbIndex) }
            groups[representation.pbIndex, default: []].append(representation)
        }
        return order.map { groups[$0]! }
    }
}
