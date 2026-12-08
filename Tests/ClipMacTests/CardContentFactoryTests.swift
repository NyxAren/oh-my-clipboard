import AppKit
import ClipCore
import SwiftUI
import Testing
@testable import ClipMac

private func item(_ kind: ClipKind, title: String, textLength: Int = 0, thumbnail: Data? = nil,
                  bundleID: String? = "com.apple.Safari") -> ClipItem {
    ClipItem(id: 1, kind: kind, title: title, sourceBundleID: bundleID, sourceAppName: bundleID == nil ? nil : "Safari",
             createdAt: .distantPast, lastCopiedAt: .distantPast, copyCount: 1, byteSize: 10,
             thumbnail: thumbnail, textLength: textLength)
}

private func pngData(width: Int, height: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: height, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                               bytesPerRow: 0, bitsPerPixel: 0)!
    return rep.representation(using: .png, properties: [:])!
}

private let appearance = AppAppearance(iconProvider: { _ in NSImage(size: NSSize(width: 16, height: 16)) })

private func make(_ item: ClipItem, extras: CardExtras? = nil) -> CardContent {
    CardContentFactory.make(item, extras: extras, appearance: appearance)
}

struct CardContentFactoryTests {
    @Test func textShowsTitleAndCharacterCount() {
        let card = make(item(.text, title: "hello", textLength: 12_345))
        guard case .text(let text) = card.body else { Issue.record("not text"); return }
        #expect(text == "hello")
        #expect(card.detail == "12,345 characters")
        #expect(card.appName == "Safari")
    }

    @Test func richShowsTitleUntilItsRichTextIsLoaded() {
        let card = make(item(.rich, title: "bold", textLength: 4))
        guard case .text(let text) = card.body else { Issue.record("not text"); return }
        #expect(text == "bold")
        #expect(card.detail == "4 characters")
    }

    @Test func richShowsLoadedRichText() {
        let card = make(item(.rich, title: "bold", textLength: 4), extras: CardExtras(richText: AttributedString("bold!")))
        guard case .rich(let text) = card.body else { Issue.record("not rich"); return }
        #expect(String(text.characters) == "bold!")
    }

    @Test func linkShowsHostAndFullURL() {
        let card = make(item(.link, title: "https://developer.apple.com/documentation"))
        guard case .link(let host, let url) = card.body else { Issue.record("not a link"); return }
        #expect(host == "developer.apple.com")
        #expect(url == "https://developer.apple.com/documentation")
        #expect(card.detail == nil)
    }

    @Test func imageShowsItsThumbnail() throws {
        let card = make(item(.image, title: "640×480", thumbnail: pngData(width: 64, height: 48)))
        guard case .image(let image) = card.body else { Issue.record("not an image"); return }
        #expect(image != nil)
    }

    @Test func imageWithoutThumbnailHasNoImage() {
        let card = make(item(.image, title: ""))
        guard case .image(let image) = card.body else { Issue.record("not an image"); return }
        #expect(image == nil)
        #expect(card.detail == nil)
    }

    @Test func imageDetailIsItsPixelSize() {
        #expect(make(item(.image, title: "5304×7952")).detail == "5304×7952")
    }

    /// 舊版存的圖片標題帶中文「圖片」，還是要讀得出尺寸。
    @Test func imageDetailReadsOlderTitles() {
        #expect(make(item(.image, title: "5304×7952 圖片")).detail == "5304×7952")
    }

    @Test func severalFilesAreListedAndCounted() {
        let urls = [URL(fileURLWithPath: "/tmp/a.pdf"), URL(fileURLWithPath: "/tmp/b.zip")]
        let card = make(item(.file, title: "a.pdf"), extras: CardExtras(fileURLs: urls))
        guard case .files(let files) = card.body else { Issue.record("not files"); return }
        #expect(files.map(\.name) == ["a.pdf", "b.zip"])
        #expect(card.detail == "2 files")
    }

    @Test func singleExistingFileShowsItsSize() throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "card-\(UUID().uuidString).txt")
        try Data(count: 2_400).write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }
        let card = make(item(.file, title: url.lastPathComponent), extras: CardExtras(fileURLs: [url]))
        #expect(card.detail == CardFormatting.byteCount(2_400))
    }

    @Test func singleMissingFileHasNoDetail() {
        let url = URL(fileURLWithPath: "/nonexistent/\(UUID().uuidString).txt")
        #expect(make(item(.file, title: url.lastPathComponent), extras: CardExtras(fileURLs: [url])).detail == nil)
    }

    @Test func fileWithoutExtrasUsesItsTitle() {
        let card = make(item(.file, title: "report.pdf"))
        guard case .files(let files) = card.body else { Issue.record("not files"); return }
        #expect(files.map(\.name) == ["report.pdf"])
    }

    @Test func unknownAppGetsGenericIconAndNeutralTint() {
        let appearance = AppAppearance(iconProvider: { _ in nil })
        let card = CardContentFactory.make(item(.text, title: "x", bundleID: nil), extras: nil, appearance: appearance)
        #expect(card.appName == "Unknown app")
        #expect(card.appIcon != nil)
        #expect(appearance.tint(for: nil) == AppAppearance.neutralTint)
    }

    @Test func appearanceIsCachedPerBundleID() {
        var asked: [String] = []
        let appearance = AppAppearance(iconProvider: { asked.append($0); return nil })
        _ = appearance.icon(for: "com.example.a")
        _ = appearance.tint(for: "com.example.a")
        _ = appearance.icon(for: "com.example.a")
        #expect(asked == ["com.example.a"])
    }
}

struct RichPreviewTests {
    @Test func richPreviewDropsColoursAndClampsFontSize() throws {
        let rtf = Data(#"{\rtf1\ansi{\fonttbl\f0 Helvetica;}{\colortbl;\red255\green255\blue255;}\f0\fs96\cf1\cb1 Big white}"#.utf8)
        let text = try #require(CardContentFactory.richPreview(fromRTF: rtf))
        let attributes = NSAttributedString(text).attributes(at: 0, effectiveRange: nil)
        #expect(attributes[.foregroundColor] == nil)
        #expect(attributes[.backgroundColor] == nil)
        #expect((attributes[.font] as? NSFont)?.pointSize == 17)
    }

    @Test func tinyFontsAreRaisedAndBoldIsKept() throws {
        let rtf = Data(#"{\rtf1\ansi{\fonttbl\f0 Helvetica;}\f0\fs10\b tiny bold}"#.utf8)
        let text = try #require(CardContentFactory.richPreview(fromRTF: rtf))
        let font = try #require(NSAttributedString(text).attributes(at: 0, effectiveRange: nil)[.font] as? NSFont)
        #expect(font.pointSize == 11)
        #expect(font.fontDescriptor.symbolicTraits.contains(.bold))
    }

    @Test func longTextIsCut() throws {
        let rtf = Data(#"{\rtf1\ansi abcdefghij}"#.utf8)
        let text = try #require(CardContentFactory.richPreview(fromRTF: rtf, maxLength: 4))
        #expect(String(text.characters) == "abcd")
    }

    @Test func garbageIsNil() {
        #expect(CardContentFactory.richPreview(fromRTF: Data("not rtf".utf8)) == nil)
    }
}
