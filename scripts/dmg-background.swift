// 畫 dmg 視窗的背景圖：兩個圖示之間的箭頭，輸出 1x、2x 兩張 PNG。
// 由 scripts/make-dmg.sh 編譯執行；座標要跟 make-dmg.sh 裡的視窗大小與圖示位置一致。
//   dmg-background <輸出資料夾>   → background.png、background@2x.png
import AppKit

let size = CGSize(width: 660, height: 400)
/// 圖示中心（Finder 座標，左上角是原點），跟 make-dmg.sh 的 APP_POS、APPS_POS 相同。
let appCenter = CGPoint(x: 165, y: 190)
let applicationsCenter = CGPoint(x: 495, y: 190)

guard CommandLine.arguments.count == 2 else {
    FileHandle.standardError.write(Data("用法：dmg-background <輸出資料夾>\n".utf8))
    exit(2)
}
let outputDirectory = URL(filePath: CommandLine.arguments[1], directoryHint: .isDirectory)

/// Finder 座標（y 往下）轉成 AppKit 座標（y 往上）。
func flip(_ point: CGPoint) -> CGPoint { CGPoint(x: point.x, y: size.height - point.y) }

func drawBackground() {
    let gradient = NSGradient(
        starting: NSColor(srgbRed: 0.97, green: 0.97, blue: 0.98, alpha: 1),
        ending: NSColor(srgbRed: 0.91, green: 0.91, blue: 0.93, alpha: 1)
    )
    gradient?.draw(in: CGRect(origin: .zero, size: size), angle: -90)

    // 箭頭：從 app 圖示右緣到 Applications 圖示左緣，留出圖示（128 pt）的空間。
    let y = flip(appCenter).y
    let start = CGPoint(x: appCenter.x + 90, y: y)
    let end = CGPoint(x: applicationsCenter.x - 90, y: y)
    let arrow = NSBezierPath()
    arrow.move(to: start)
    arrow.line(to: end)
    arrow.move(to: CGPoint(x: end.x - 16, y: y + 16))
    arrow.line(to: end)
    arrow.line(to: CGPoint(x: end.x - 16, y: y - 16))
    arrow.lineWidth = 5
    arrow.lineCapStyle = .round
    arrow.lineJoinStyle = .round
    NSColor(srgbRed: 0.56, green: 0.56, blue: 0.60, alpha: 1).setStroke()
    arrow.stroke()
}

func render(scale: Int, to url: URL) throws {
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: Int(size.width) * scale, pixelsHigh: Int(size.height) * scale,
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
    ) else { throw CocoaError(.fileWriteUnknown) }
    rep.size = size
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    drawBackground()
    NSGraphicsContext.restoreGraphicsState()
    guard let png = rep.representation(using: .png, properties: [:]) else { throw CocoaError(.fileWriteUnknown) }
    try png.write(to: url)
}

do {
    try render(scale: 1, to: outputDirectory.appending(path: "background.png"))
    try render(scale: 2, to: outputDirectory.appending(path: "background@2x.png"))
} catch {
    FileHandle.standardError.write(Data("畫背景圖失敗：\(error)\n".utf8))
    exit(1)
}
