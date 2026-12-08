import AppKit
import ClipCore
import SwiftUI
import UniformTypeIdentifiers
@testable import ClipMac

/// 外觀審查：用假資料畫出面板與設定視窗，淺色、深色各一張。
/// ImageRenderer 要在行程裡先建過 NSHostingView 視窗才畫得出 Liquid Glass，做成執行檔比較好控制。
///   ShelfSnapshot [--language <L10n.languages 其中之一>] <輸出資料夾> [桌布圖片]（scripts/shelf-snapshot.sh 會兩種語言都畫）
/// 沒給桌布就用漸層當背景；玻璃要看起來對，最好給一張自己的桌布。
enum Samples {
    /// 介面語言；假資料也跟著換（繁中用中文，其他語言用英文），截圖才像使用者看到的畫面。
    static var language = "zh-Hant"

    static func text(_ english: String, _ chinese: String) -> String {
        language == "zh-Hant" ? chinese : english
    }

    static let now = Date(timeIntervalSince1970: 1_800_000_000)
    static let canvas = CGSize(width: 1512, height: 420)

    @ViewBuilder
    static func backdrop(_ wallpaper: NSImage?) -> some View {
        if let wallpaper {
            Image(nsImage: wallpaper).resizable().aspectRatio(contentMode: .fill)
                .frame(width: canvas.width, height: canvas.height).clipped()
        } else {
            LinearGradient(colors: [.indigo, .teal], startPoint: .topLeading, endPoint: .bottomTrailing)
        }
    }

    /// 範例照片：畫一張夕陽色的漸層，不讀使用者的檔案。
    static let photo = NSImage(size: NSSize(width: 512, height: 340), flipped: false) { rect in
        NSGradient(colors: [.systemOrange, .systemPink, .systemPurple])?.draw(in: rect, angle: 70)
        return true
    }

    static func app(_ path: String) -> (icon: NSImage, tint: Color) {
        let icon = NSWorkspace.shared.icon(forFile: path)
        return (icon, Color(nsColor: AppTint.color(for: icon)))
    }

    static func card(_ id: Int64, _ kind: ClipKind, _ appName: String, _ appPath: String, _ body: CardContent.Body,
                             minutesAgo: Double, detail: String?) -> CardContent {
        let (icon, tint) = app(appPath)
        return CardContent(id: id, kind: kind, appName: appName, appIcon: icon, tint: tint, body: body,
                           date: now.addingTimeInterval(-minutesAgo * 60), detail: detail)
    }

    static func sampleCards() -> [CardContent] {
        let note = text(
            "Meeting with the design team tomorrow at 3 PM. Bring the new wireframes and the user interview summary.\n\nAfterwards, turn the feedback into a to-do list and send it to the PM by Friday.",
            "明天下午三點跟設計團隊開會，記得帶上新版的線框圖和使用者訪談摘要。\n\n會後要把回饋整理成待辦清單，週五前寄給 PM。")
        let rich = NSMutableAttributedString(string: text("Q3 Business Summary\n", "第三季營運摘要\n"), attributes: [.font: NSFont.systemFont(ofSize: 15, weight: .bold)])
        rich.append(NSAttributedString(string: text("Revenue grew ", "營收成長 "), attributes: [.font: NSFont.systemFont(ofSize: 13)]))
        rich.append(NSAttributedString(string: "18%", attributes: [.font: NSFont.systemFont(ofSize: 13, weight: .semibold), .foregroundColor: NSColor.systemGreen]))
        rich.append(NSAttributedString(string: text(", mostly from new customers and renewals. Next quarter’s focus: ", "，主要來自新客戶與續約。下一季重點："), attributes: [.font: NSFont.systemFont(ofSize: 13)]))
        rich.append(NSAttributedString(string: text("reducing churn", "降低流失率"), attributes: [.font: NSFont.systemFont(ofSize: 13), .underlineStyle: NSUnderlineStyle.single.rawValue]))
        let chat = text("Sounds good 👌 I’ll send you the files later", "好喔 👌 我晚點把檔案傳給你")
        let pdf = NSWorkspace.shared.icon(for: .pdf), zip = NSWorkspace.shared.icon(for: .zip), png = NSWorkspace.shared.icon(for: .png)
        let code = "git log --oneline main..HEAD\ngit push -u origin m3-capture"

        return [
            card(1, .text, text("Notes", "備忘錄"), "/System/Applications/Notes.app", .text(note), minutesAgo: 0.2, detail: CardFormatting.characterCount(note.count)),
            card(2, .link, "Safari", "/Applications/Safari.app",
                 .link(host: "developer.apple.com", url: "https://developer.apple.com/documentation/swiftui/view/glasseffect(_:in:)"),
                 minutesAgo: 3, detail: nil),
            card(3, .image, text("Preview", "預覽程式"), "/System/Applications/Preview.app", .image(Samples.photo), minutesAgo: 12, detail: "5304×7952"),
            card(4, .rich, "Pages", "/Applications/Pages.app", .rich(AttributedString(rich)), minutesAgo: 25, detail: CardFormatting.characterCount(rich.string.count)),
            card(5, .file, "Finder", "/System/Library/CoreServices/Finder.app", .files([.init(name: text("Q3-2026-Report.pdf", "季報-2026Q3.pdf"), icon: pdf)]), minutesAgo: 48, detail: "2.4 MB"),
            card(6, .text, text("Terminal", "終端機"), "/System/Applications/Utilities/Terminal.app", .text(code), minutesAgo: 70, detail: CardFormatting.characterCount(code.count)),
            card(7, .text, "LINE", "/Applications/LINE.app", .text(chat), minutesAgo: 130, detail: CardFormatting.characterCount(chat.count)),
            card(8, .file, "Finder", "/System/Library/CoreServices/Finder.app",
                 .files([.init(name: text("Mockup.png", "設計稿.png"), icon: png), .init(name: text("Assets.zip", "素材.zip"), icon: zip),
                         .init(name: text("Readme.pdf", "說明.pdf"), icon: pdf)]),
                 minutesAgo: 300, detail: localized("\(3) files")),
            card(9, .link, "Arc", "/Applications/Arc.app", .link(host: "github.com", url: "https://github.com/apple/swift-testing"), minutesAgo: 1500, detail: nil),
        ]
    }
}

func render(scheme: ColorScheme, wallpaper: NSImage?) -> NSImage? {
    let view = ZStack(alignment: .bottom) {
        Samples.backdrop(wallpaper)
        // 不包 ScrollView：ImageRenderer 畫不出 NSScrollView。超出右邊的卡片被裁掉，跟實際畫面一樣。
        ShelfChrome(totalCount: 1_284) {
            SearchCapsule { SearchPlaceholder() }
        } row: {
            HStack(spacing: 0) {
                CardRow(cards: Samples.sampleCards(), selectedID: 1, now: Samples.now)
                    .padding(.horizontal, ShelfMetrics.rowInset)
                    .fixedSize()
                Spacer(minLength: 0)
            }
            .frame(width: Samples.canvas.width - 2 * ShelfMetrics.panelMargin, alignment: .leading)
            .clipped()
        }
        .padding(.horizontal, ShelfMetrics.panelMargin)
        .padding(.bottom, ShelfMetrics.panelMargin)
    }
    .frame(width: Samples.canvas.width, height: Samples.canvas.height)
    .environment(\.colorScheme, scheme)

    var image: NSImage?
    NSAppearance(named: scheme == .dark ? .darkAqua : .aqua)!.performAsCurrentDrawingAppearance {
        let renderer = ImageRenderer(content: view)
        renderer.scale = 2
        image = renderer.nsImage
    }
    return image
}

/// 設定視窗不給登入項目真的改系統設定。
final class SampleLoginItem: LoginItem {
    var status: LoginItemStatus = .enabled
    func setEnabled(_ enabled: Bool) throws { status = enabled ? .enabled : .disabled }
}

/// SwiftUI 的版面更新靠 run loop；async 函式裡不能直接呼叫 `RunLoop.run`。
func pumpRunLoop() {
    RunLoop.main.run(until: Date().addingTimeInterval(0.1))
}

/// 設定視窗。資料用記憶體 DB 和獨立的 UserDefaults suite，結束時刪掉。
func renderSettings(scheme: ColorScheme) async throws -> NSBitmapImageRep {
    let suite = "oh-my-clipboard-snapshot-\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suite)!
    defer { defaults.removePersistentDomain(forName: suite) }
    let settings = AppSettings(defaults: defaults)
    settings.addExcludedApp(ExcludedApp(bundleID: "com.apple.Terminal", name: Samples.text("Terminal", "終端機")))
    settings.addExcludedApp(ExcludedApp(bundleID: "com.apple.Notes", name: Samples.text("Notes", "備忘錄")))
    let store = try ClipStore(path: ":memory:")
    for index in 0..<128 {
        let text = Samples.text("Sample item \(index)", "範例項目 \(index)")
        _ = try await store.upsert(NewClip(
            kind: .text, checksum: Data(text.utf8), title: text, searchText: text,
            sourceBundleID: nil, sourceAppName: nil, copiedAt: Samples.now.addingTimeInterval(Double(-index) * 3_600),
            representations: [Representation(pbIndex: 0, uti: "public.utf8-plain-text", data: Data(text.utf8))],
            thumbnail: nil))
    }
    let model = SettingsModel(settings: settings, store: store, loginItem: SampleLoginItem(), now: { Samples.now })
    model.language = InterfaceLanguage(defaults: defaults, domain: suite)  // 寫在暫時的 suite，跟著刪掉
    await model.refresh()
    // 假裝找到新版本，畫出「關於」最複雜的狀態；不啟動 Sparkle、不連網。
    let updates = Updater(settings: settings, currentVersion: "0.1.0", startsUpdater: false)
    updates.found(version: "0.2.0")
    model.updates = updates
    model.isAccessibilityTrusted = false  // 畫出「未開啟」那一列

    return capture(SettingsView(model: model, chooseApp: { nil }), title: localized("oh-my-clipboard Settings"), scheme: scheme)
}

/// 歡迎視窗：還沒授權、已經授權各一張。
func renderWelcome(scheme: ColorScheme, trusted: Bool) -> NSBitmapImageRep {
    let icon = NSImage(contentsOfFile: "assets/logo.png") ?? NSWorkspace.shared.icon(for: .application)
    let view = WelcomeView(icon: icon, hotKeyName: KeyCombo.defaultShelf.displayName, isTrusted: trusted,
                           openAccessibilitySettings: {}, done: {})
    return capture(view, title: "", scheme: scheme)
}

/// 用透明的 NSWindow 畫 SwiftUI 視窗（ImageRenderer 畫不出 Form），含標題列。
func capture(_ view: some View, title: String, scheme: ColorScheme) -> NSBitmapImageRep {
    let hosting = NSHostingController(rootView: view)
    hosting.sizingOptions = [.preferredContentSize]
    let window = NSWindow(contentViewController: hosting)
    window.styleMask = [.titled, .closable]
    window.title = title
    window.appearance = NSAppearance(named: scheme == .dark ? .darkAqua : .aqua)
    // 放在主螢幕上但完全透明：螢幕外的視窗只有 1 倍解析度，放在 Retina 螢幕上才會畫成 2 倍。
    window.alphaValue = 0
    // NSScreen.main 是有鍵盤焦點的螢幕，可能是 1 倍的外接螢幕，所以挑倍數最高的那台。
    let sharpest = NSScreen.screens.max { $0.backingScaleFactor < $1.backingScaleFactor }
    window.setFrameOrigin(sharpest?.frame.origin ?? .zero)
    window.orderBack(nil)
    defer { window.orderOut(nil) }
    // 讓 SwiftUI 跑完版面與 refresh 後的更新。
    for _ in 0..<5 {
        pumpRunLoop()
        window.layoutIfNeeded()
    }
    let frameView = window.contentView!.superview!
    let rep = frameView.bitmapImageRepForCachingDisplay(in: frameView.bounds)!
    frameView.cacheDisplay(in: frameView.bounds, to: rep)
    return rep
}

let app = NSApplication.shared
app.setActivationPolicy(.prohibited)
// 行程裡要先有一個掛著 NSHostingView 的視窗（不必顯示），ImageRenderer 才會畫出 Liquid Glass。
let warmUp = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 10, height: 10), styleMask: [.borderless], backing: .buffered, defer: false)
warmUp.contentView = NSHostingView(rootView: Text(""))
var arguments = Array(CommandLine.arguments.dropFirst())
if let flag = arguments.firstIndex(of: "--language"), flag + 1 < arguments.count {
    Samples.language = arguments[flag + 1]
    arguments.removeSubrange(flag...flag + 1)
}
guard L10n.use(language: Samples.language) else {
    FileHandle.standardError.write(Data("unsupported language \(Samples.language); use one of \(L10n.languages)\n".utf8)); exit(2)
}
let directory = URL(fileURLWithPath: arguments.first ?? ".")
let wallpaper = arguments.dropFirst().first.flatMap(NSImage.init(contentsOfFile:))
for scheme in [ColorScheme.light, .dark] {
    guard let tiff = render(scheme: scheme, wallpaper: wallpaper)?.tiffRepresentation,
          let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) else {
        FileHandle.standardError.write(Data("render failed\n".utf8)); exit(1)
    }
    let url = directory.appending(path: "shelf-\(scheme == .dark ? "dark" : "light").png")
    try png.write(to: url)
    print(url.path)
}
for scheme in [ColorScheme.light, .dark] {
    for trusted in [false, true] {
        let png = renderWelcome(scheme: scheme, trusted: trusted).representation(using: .png, properties: [:])!
        let url = directory.appending(path: "welcome-\(trusted ? "on" : "off")-\(scheme == .dark ? "dark" : "light").png")
        try png.write(to: url)
        print(url.path)
    }
    guard let png = try await renderSettings(scheme: scheme).representation(using: .png, properties: [:]) else {
        FileHandle.standardError.write(Data("settings render failed\n".utf8)); exit(1)
    }
    let url = directory.appending(path: "settings-\(scheme == .dark ? "dark" : "light").png")
    try png.write(to: url)
    print(url.path)
}
