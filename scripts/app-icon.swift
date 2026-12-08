// 畫 app 圖示：深色夜空、往後疊的三張剪貼卡、一顆閃光。每個尺寸直接畫，不從大圖縮小。
// 由 scripts/make-icon.sh 編譯執行，輸出 iconutil 要的 .iconset 資料夾。
//   app-icon <輸出的 .iconset 資料夾>
// 版面照 macOS 的圖示格線：1024 畫布裡 824×824 的本體，連續曲率圓角 185.4。
import AppKit
import SwiftUI

let canvas: CGFloat = 1024
let bodySize: CGFloat = 824
let corner: CGFloat = 185.4

func hex(_ value: UInt32, _ alpha: Double = 1) -> Color {
    Color(.sRGB, red: Double((value >> 16) & 0xFF) / 255, green: Double((value >> 8) & 0xFF) / 255,
          blue: Double(value & 0xFF) / 255, opacity: alpha)
}

let blue = hex(0x0A84FF), orange = hex(0xFF9F0A), green = hex(0x30D158), yellow = hex(0xFFD60A), violet = hex(0x8B5CF6)

/// 一張剪貼卡：頂部色帶加幾行灰色的字，跟面板裡的卡片同一個樣子。
struct Card: View {
    let band: Color
    let width: CGFloat = 420
    let height: CGFloat = 300
    let radius: CGFloat = 50

    var body: some View {
        ZStack(alignment: .top) {
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(LinearGradient(colors: [.white, hex(0xF2F2F7)], startPoint: .top, endPoint: .bottom))
            VStack(alignment: .leading, spacing: 0) {
                Rectangle()
                    .fill(LinearGradient(colors: [band, band.opacity(0.85)], startPoint: .top, endPoint: .bottom))
                    .frame(height: height * 0.2)
                VStack(alignment: .leading, spacing: height * 0.075) {
                    Capsule().fill(hex(0xC7C7CC)).frame(width: width * 0.72, height: height * 0.05)
                    Capsule().fill(hex(0xC7C7CC)).frame(width: width * 0.45, height: height * 0.05)
                }
                .padding(.top, height * 0.12)
                .padding(.leading, width * 0.13)
                Spacer(minLength: 0)
            }
        }
        .frame(width: width, height: height)
        .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
    }
}

/// 四芒星：四個尖端之間用往中心內凹的曲線連起來（選單列圖示用同一個造型）。
struct Sparkle: Shape {
    func path(in rect: CGRect) -> Path {
        let c = CGPoint(x: rect.midX, y: rect.midY), r = rect.width / 2, k = r * 0.18
        var path = Path()
        path.move(to: CGPoint(x: c.x, y: c.y - r))
        path.addQuadCurve(to: CGPoint(x: c.x + r, y: c.y), control: CGPoint(x: c.x + k, y: c.y - k))
        path.addQuadCurve(to: CGPoint(x: c.x, y: c.y + r), control: CGPoint(x: c.x + k, y: c.y + k))
        path.addQuadCurve(to: CGPoint(x: c.x - r, y: c.y), control: CGPoint(x: c.x - k, y: c.y + k))
        path.addQuadCurve(to: CGPoint(x: c.x, y: c.y - r), control: CGPoint(x: c.x - k, y: c.y - k))
        path.closeSubpath()
        return path
    }
}

struct AppIcon: View {
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: corner, style: .continuous)
        ZStack {
            shape.fill(LinearGradient(colors: [hex(0x2A2470), hex(0x13123A), hex(0x0B0B1E)], startPoint: .top, endPoint: .bottom))
            RadialGradient(colors: [violet.opacity(0.55), .clear], center: UnitPoint(x: 0.5, y: 0.62), startRadius: 0, endRadius: 420)
            ZStack {
                Card(band: green).brightness(-0.42).scaleEffect(0.74).offset(y: -175)
                Card(band: orange).brightness(-0.22).scaleEffect(0.86).offset(y: -95)
                Card(band: blue).offset(y: 20).shadow(color: violet.opacity(0.6), radius: 40, y: 10)
                Sparkle().fill(LinearGradient(colors: [.white, yellow], startPoint: .top, endPoint: .bottom))
                    .frame(width: 150, height: 150).offset(x: 215, y: -150)
                    .shadow(color: yellow.opacity(0.7), radius: 24)
                Sparkle().fill(.white.opacity(0.85)).frame(width: 60, height: 60).offset(x: 285, y: -40)
            }
            .offset(y: 40)
        }
        .frame(width: bodySize, height: bodySize)
        .clipShape(shape)
        // 上緣一道細亮邊，在深色 Dock 裡也看得出輪廓。
        .overlay(shape.strokeBorder(LinearGradient(colors: [.white.opacity(0.35), .clear], startPoint: .top, endPoint: .center), lineWidth: 3))
        .frame(width: canvas, height: canvas)
    }
}

guard CommandLine.arguments.count == 2 else {
    FileHandle.standardError.write(Data("用法：app-icon <輸出的 .iconset 資料夾>\n".utf8))
    exit(2)
}
let output = URL(filePath: CommandLine.arguments[1], directoryHint: .isDirectory)
try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)

MainActor.assumeIsolated {
    // iconutil 要的檔名：icon_<點>x<點>[@2x].png
    for points in [16, 32, 128, 256, 512] {
        for scale in [1, 2] {
            let renderer = ImageRenderer(content: AppIcon())
            renderer.scale = CGFloat(points * scale) / canvas
            guard let image = renderer.cgImage,
                  let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else {
                FileHandle.standardError.write(Data("畫不出 \(points)pt @\(scale)x\n".utf8))
                exit(1)
            }
            let name = scale == 1 ? "icon_\(points)x\(points).png" : "icon_\(points)x\(points)@2x.png"
            try! png.write(to: output.appending(path: name))
        }
    }
}
