import AppKit

/// 卡片頂部色帶的顏色：取 app 圖示的主色。
/// 顏色由圖示決定、不是手調的，但會限制在白字讀得清楚的亮度範圍內。
enum AppTint {
    static let brightnessRange: ClosedRange<CGFloat> = 0.38...0.72
    static let saturationRange: ClosedRange<CGFloat> = 0.30...0.80
    private static let sampleSize = 32
    private static let hueBins = 18

    static func color(for icon: NSImage) -> NSColor {
        let pixels = samplePixels(of: icon)
        guard !pixels.isEmpty else { return neutral(brightness: 0.45) }

        // 依色相分組，權重是飽和度 × 亮度；灰階（低飽和）與接近黑色的像素不投票。
        var weights = [CGFloat](repeating: 0, count: hueBins)
        var sums = [(r: CGFloat, g: CGFloat, b: CGFloat, n: CGFloat)](repeating: (0, 0, 0, 0), count: hueBins)
        for pixel in pixels {
            let color = NSColor(srgbRed: pixel.r, green: pixel.g, blue: pixel.b, alpha: 1)
            let saturation = color.saturationComponent, brightness = color.brightnessComponent
            guard saturation > 0.25, brightness > 0.2 else { continue }
            let bin = min(hueBins - 1, Int(color.hueComponent * CGFloat(hueBins)))
            let weight = saturation * brightness
            weights[bin] += weight
            sums[bin] = (sums[bin].r + pixel.r * weight, sums[bin].g + pixel.g * weight, sums[bin].b + pixel.b * weight, sums[bin].n + weight)
        }

        guard let best = weights.indices.max(by: { weights[$0] < weights[$1] }),
              weights[best] > CGFloat(pixels.count) * 0.02
        else {
            let average = pixels.reduce(CGFloat(0)) { $0 + ($1.r + $1.g + $1.b) / 3 } / CGFloat(pixels.count)
            return neutral(brightness: average)
        }
        let sum = sums[best]
        return clamp(NSColor(srgbRed: sum.r / sum.n, green: sum.g / sum.n, blue: sum.b / sum.n, alpha: 1))
    }

    private static func neutral(brightness: CGFloat) -> NSColor {
        let value = min(max(brightness * 0.6, brightnessRange.lowerBound), brightnessRange.lowerBound + 0.1)
        return NSColor(srgbRed: value, green: value, blue: value, alpha: 1)
    }

    private static func clamp(_ color: NSColor) -> NSColor {
        NSColor(
            hue: color.hueComponent,
            saturation: min(max(color.saturationComponent, saturationRange.lowerBound), saturationRange.upperBound),
            brightness: min(max(color.brightnessComponent, brightnessRange.lowerBound), brightnessRange.upperBound),
            alpha: 1
        ).usingColorSpace(.sRGB)!
    }

    /// 把圖示畫成 32×32 的 sRGB 點陣，回傳不透明的像素（alpha > 0.6，已除掉預乘）。
    private static func samplePixels(of icon: NSImage) -> [(r: CGFloat, g: CGFloat, b: CGFloat)] {
        let size = sampleSize
        guard let context = CGContext(
            data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: size * 4,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return [] }
        var rect = CGRect(x: 0, y: 0, width: size, height: size)
        guard let image = icon.cgImage(forProposedRect: &rect, context: nil, hints: nil) else { return [] }
        context.draw(image, in: rect)
        guard let data = context.data else { return [] }

        let bytes = data.bindMemory(to: UInt8.self, capacity: size * size * 4)
        var pixels: [(r: CGFloat, g: CGFloat, b: CGFloat)] = []
        for offset in stride(from: 0, to: size * size * 4, by: 4) {
            let alpha = CGFloat(bytes[offset + 3]) / 255
            guard alpha > 0.6 else { continue }
            pixels.append((CGFloat(bytes[offset]) / 255 / alpha, CGFloat(bytes[offset + 1]) / 255 / alpha, CGFloat(bytes[offset + 2]) / 255 / alpha))
        }
        return pixels
    }
}
