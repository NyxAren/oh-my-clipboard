import AppKit
import Testing
@testable import ClipMac

/// 畫一個「圖示」：大部分是 background，中間一塊 foreground。
private func icon(background: NSColor, foreground: NSColor? = nil, transparentEdge: Bool = false) -> NSImage {
    NSImage(size: NSSize(width: 64, height: 64), flipped: false) { rect in
        if transparentEdge {
            NSColor.clear.setFill()
            rect.fill()
            background.setFill()
            NSBezierPath(roundedRect: rect.insetBy(dx: 8, dy: 8), xRadius: 12, yRadius: 12).fill()
        } else {
            background.setFill()
            rect.fill()
        }
        if let foreground {
            foreground.setFill()
            rect.insetBy(dx: 24, dy: 24).fill()
        }
        return true
    }
}

private func hsb(_ color: NSColor) -> (hue: CGFloat, saturation: CGFloat, brightness: CGFloat) {
    let rgb = color.usingColorSpace(.sRGB)!
    return (rgb.hueComponent, rgb.saturationComponent, rgb.brightnessComponent)
}

struct AppTintTests {
    @Test func picksTheDominantHue() {
        let tint = hsb(AppTint.color(for: icon(background: .systemBlue, foreground: .white)))
        #expect(abs(tint.hue - hsb(.systemBlue).hue) < 0.05)
    }

    @Test func ignoresTransparentPixels() {
        let tint = hsb(AppTint.color(for: icon(background: .systemGreen, transparentEdge: true)))
        #expect(abs(tint.hue - hsb(.systemGreen).hue) < 0.05)
    }

    @Test func colorfulMinorityBeatsGrayMajority() {
        // 像 Terminal 那種大面積深灰、少量彩色的圖示：取彩色的部分。
        let tint = hsb(AppTint.color(for: icon(background: NSColor(white: 0.15, alpha: 1), foreground: .systemOrange)))
        #expect(abs(tint.hue - hsb(.systemOrange).hue) < 0.05)
    }

    @Test func grayIconsGetANeutralTint() {
        let tint = hsb(AppTint.color(for: icon(background: NSColor(white: 0.9, alpha: 1))))
        #expect(tint.saturation < 0.1)
    }

    @Test(arguments: [NSColor.white, NSColor.systemYellow, NSColor.black, NSColor(red: 0.1, green: 0, blue: 0.3, alpha: 1)])
    func tintIsDarkEnoughForWhiteTextButNotBlack(color: NSColor) {
        let brightness = hsb(AppTint.color(for: icon(background: color))).brightness
        #expect(brightness >= AppTint.brightnessRange.lowerBound - 0.001)
        #expect(brightness <= AppTint.brightnessRange.upperBound + 0.001)
    }
}
