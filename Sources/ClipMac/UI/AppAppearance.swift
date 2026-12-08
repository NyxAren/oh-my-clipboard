import AppKit
import SwiftUI

/// 每個來源 app 的圖示與色帶顏色，依 bundle id 快取：算顏色要取樣圖示，不能每張卡片重算。
final class AppAppearance {
    /// 不知道來源、或找不到這個 app 時的色帶顏色。
    static let neutralTint = Color(nsColor: NSColor(white: 0.45, alpha: 1))

    static let live: (String) -> NSImage? = { bundleID in
        NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID).map { NSWorkspace.shared.icon(forFile: $0.path) }
    }

    private let iconProvider: (String) -> NSImage?
    private var cache: [String: (icon: NSImage, tint: Color)] = [:]
    private lazy var genericIcon = NSWorkspace.shared.icon(for: .applicationBundle)

    init(iconProvider: @escaping (String) -> NSImage? = live) {
        self.iconProvider = iconProvider
    }

    func icon(for bundleID: String?) -> NSImage { lookup(bundleID).icon }

    func tint(for bundleID: String?) -> Color { lookup(bundleID).tint }

    private func lookup(_ bundleID: String?) -> (icon: NSImage, tint: Color) {
        guard let bundleID else { return (genericIcon, Self.neutralTint) }
        if let cached = cache[bundleID] { return cached }
        let entry = iconProvider(bundleID).map { ($0, Color(nsColor: AppTint.color(for: $0))) } ?? (genericIcon, Self.neutralTint)
        cache[bundleID] = entry
        return entry
    }
}
