import AppKit

/// 選單列圖示：往後疊的三張卡片（後面兩張只露出圓角上緣）加一顆閃光，跟 app 圖示同一個造型。
/// template 圖：只畫黑色與透明，系統依選單列的明暗自動上色。座標是 18×18 點、左上角原點。
public enum StatusBarIcon {
    static let size = CGSize(width: 18, height: 18)
    private static let lineWidth: CGFloat = 1.4
    private static let cardRadius: CGFloat = 2.4
    /// 卡片的水平中心；右上角留給閃光。
    private static let centerX: CGFloat = 7.7
    private static let cardHeight: CGFloat = 8.4
    /// 後面的卡片被前一張擋住的範圍比卡片本身大一圈，留出縫。
    private static let gap: CGFloat = 1.2

    /// 由後往前：寬度、中心 y。
    private static let cards: [(width: CGFloat, midY: CGFloat)] = [(8.6, 6.7), (10.8, 9.8), (13, 12.9)]
    private static let sparkleCenter = CGPoint(x: 14.6, y: 3.6)

    /// 有新版本時右下角的小圓點。
    static let badgeCenter = CGPoint(x: 15.3, y: 14.6)

    /// `badge`：右下角加一個小圓點（有新版本可以下載）。
    public static func image(accessibilityDescription: String?, badge: Bool = false) -> NSImage {
        let image = NSImage(size: size, flipped: true) { _ in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            draw(in: context, badge: badge)
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = accessibilityDescription
        return image
    }

    /// 測試用：畫成點陣（左上角原點）。
    static func bitmap(scale: CGFloat, badge: Bool = false) -> NSBitmapImageRep? {
        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: Int(size.width * scale), pixelsHigh: Int(size.height * scale),
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
        ), let graphics = NSGraphicsContext(bitmapImageRep: rep) else { return nil }
        let context = graphics.cgContext
        // 點陣的原點在左下；翻成左上，跟 flipped 的 NSImage 一致。
        context.translateBy(x: 0, y: size.height * scale)
        context.scaleBy(x: scale, y: -scale)
        draw(in: context, badge: badge)
        context.flush()
        return rep
    }

    private static func draw(in context: CGContext, badge: Bool) {
        context.setFillColor(NSColor.black.cgColor)
        context.setStrokeColor(NSColor.black.cgColor)
        context.setLineWidth(lineWidth)
        for (index, card) in cards.enumerated() {
            let rect = CGRect(x: centerX - card.width / 2, y: card.midY - cardHeight / 2, width: card.width, height: cardHeight)
            // 先挖掉這張蓋住的地方，後面那張只剩露出來的上緣。
            clear(CGPath(roundedRect: rect.insetBy(dx: -gap, dy: -gap), cornerWidth: cardRadius + gap, cornerHeight: cardRadius + gap, transform: nil), in: context)
            let inset = rect.insetBy(dx: lineWidth / 2, dy: lineWidth / 2)
            let radius = cardRadius - lineWidth / 2
            context.addPath(CGPath(roundedRect: inset, cornerWidth: radius, cornerHeight: radius, transform: nil))
            context.strokePath()
            if index == cards.count - 1 {
                // 最前面那張的頂部色帶。
                context.saveGState()
                context.addPath(CGPath(roundedRect: rect, cornerWidth: cardRadius, cornerHeight: cardRadius, transform: nil))
                context.clip()
                context.fill(CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: 3.8))
                context.restoreGState()
            }
        }
        clear(sparkle(center: sparkleCenter, radius: 4.7), in: context)
        context.addPath(sparkle(center: sparkleCenter, radius: 3.5))
        context.fillPath()
        if badge {
            // 先挖出一圈縫，圓點才不會黏在卡片上。
            clear(CGPath(ellipseIn: CGRect(x: badgeCenter.x - 4, y: badgeCenter.y - 4, width: 8, height: 8), transform: nil), in: context)
            context.fillEllipse(in: CGRect(x: badgeCenter.x - 2.7, y: badgeCenter.y - 2.7, width: 5.4, height: 5.4))
        }
    }

    private static func clear(_ path: CGPath, in context: CGContext) {
        context.saveGState()
        context.setBlendMode(.clear)
        context.addPath(path)
        context.fillPath()
        context.restoreGState()
    }

    /// 四芒星：四個尖端之間用往中心內凹的曲線連起來。
    static func sparkle(center c: CGPoint, radius r: CGFloat) -> CGPath {
        let k = r * 0.18
        let path = CGMutablePath()
        path.move(to: CGPoint(x: c.x, y: c.y - r))
        path.addQuadCurve(to: CGPoint(x: c.x + r, y: c.y), control: CGPoint(x: c.x + k, y: c.y - k))
        path.addQuadCurve(to: CGPoint(x: c.x, y: c.y + r), control: CGPoint(x: c.x + k, y: c.y + k))
        path.addQuadCurve(to: CGPoint(x: c.x - r, y: c.y), control: CGPoint(x: c.x - k, y: c.y + k))
        path.addQuadCurve(to: CGPoint(x: c.x, y: c.y - r), control: CGPoint(x: c.x - k, y: c.y - k))
        path.closeSubpath()
        return path
    }
}
