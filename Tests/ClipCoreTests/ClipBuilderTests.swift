import CryptoKit
import Foundation
import Testing
@testable import ClipCore

private let now = Date(timeIntervalSince1970: 1_800_000_000)

private func rep(_ uti: String, _ text: String, item: Int = 0) -> Representation {
    Representation(pbIndex: item, uti: uti, data: Data(text.utf8))
}

private func fileRep(_ path: String, item: Int) -> Representation {
    Representation(pbIndex: item, uti: "public.file-url", data: URL(fileURLWithPath: path).dataRepresentation)
}

private func build(_ reps: [Representation], source: ClipSource? = nil, builder: ClipBuilder = ClipBuilder()) throws -> NewClip {
    try builder.build(reps, source: source, copiedAt: now)
}

struct ClipBuilderTextTests {
    @Test func plainTextIsText() throws {
        let clip = try build([rep("public.utf8-plain-text", "hello world")])
        #expect(clip.kind == .text)
        #expect(clip.title == "hello world")
        #expect(clip.searchText == "hello world")
        #expect(clip.copiedAt == now)
        #expect(clip.representations == [rep("public.utf8-plain-text", "hello world")])
        #expect(clip.thumbnail == nil)
    }

    @Test func checksumIgnoresUnicodeNormalization() throws {
        let precomposed = try build([rep("public.utf8-plain-text", "caf\u{E9}")])
        let decomposed = try build([rep("public.utf8-plain-text", "cafe\u{301}")])
        #expect(precomposed.checksum == decomposed.checksum)
    }

    @Test func checksumIgnoresExtraVolatileTypes() throws {
        let first = try build([rep("public.utf8-plain-text", "same"), rep("com.example.session", "a1")])
        let second = try build([rep("public.utf8-plain-text", "same"), rep("com.example.session", "b2")])
        #expect(first.checksum == second.checksum)
        #expect(first.checksum.count == 32)
    }

    @Test func differentTextHasDifferentChecksum() throws {
        #expect(try build([rep("public.utf8-plain-text", "a")]).checksum
            != build([rep("public.utf8-plain-text", "b")]).checksum)
    }

    @Test func titleIsTrimmedAndCappedAt200Characters() throws {
        let long = "  \n" + String(repeating: "字", count: 300) + "\n"
        let clip = try build([rep("public.utf8-plain-text", long)])
        #expect(clip.title == String(repeating: "字", count: 200))
        #expect(clip.searchText == long)
    }

    @Test func whitespaceOnlyTextIsStillText() throws {
        let clip = try build([rep("public.utf8-plain-text", "   ")])
        #expect(clip.kind == .text)
        #expect(clip.title == "   ")
    }

    @Test func readsUTF16PlainTextWhenNoUTF8() throws {
        let utf16 = Representation(pbIndex: 0, uti: "public.utf16-plain-text", data: "嗨".data(using: .utf16LittleEndian)!)
        let clip = try build([utf16])
        #expect(clip.kind == .text)
        #expect(clip.searchText == "嗨")
    }

    @Test func carriesSource() throws {
        let clip = try build([rep("public.utf8-plain-text", "x")], source: ClipSource(bundleID: "com.apple.Notes", appName: "備忘錄"))
        #expect(clip.sourceBundleID == "com.apple.Notes")
        #expect(clip.sourceAppName == "備忘錄")
    }
}

struct ClipBuilderRichAndLinkTests {
    @Test func textWithRTFIsRich() throws {
        let clip = try build([rep("public.rtf", "{\\rtf1 bold}"), rep("public.utf8-plain-text", "bold")])
        #expect(clip.kind == .rich)
        #expect(clip.title == "bold")
        #expect(clip.searchText == "bold")
    }

    @Test func richChecksumDependsOnFormatting() throws {
        let plain = try build([rep("public.utf8-plain-text", "bold")])
        let rtfA = try build([rep("public.utf8-plain-text", "bold"), rep("public.rtf", "{\\rtf1 \\b bold}")])
        let rtfB = try build([rep("public.utf8-plain-text", "bold"), rep("public.rtf", "{\\rtf1 \\i bold}")])
        #expect(rtfA.checksum != rtfB.checksum)
        #expect(rtfA.checksum != plain.checksum)
    }

    @Test func richPrefersRTFOverHTMLForChecksum() throws {
        let a = try build([rep("public.utf8-plain-text", "t"), rep("public.rtf", "{r}"), rep("public.html", "<b>1</b>")])
        let b = try build([rep("public.utf8-plain-text", "t"), rep("public.rtf", "{r}"), rep("public.html", "<b>2</b>")])
        #expect(a.checksum == b.checksum)
    }

    @Test func textWithHTMLOnlyIsRich() throws {
        #expect(try build([rep("public.utf8-plain-text", "t"), rep("public.html", "<b>t</b>")]).kind == .rich)
    }

    @Test func spreadsheetCellWithImageIsRich() throws {
        let reps = [
            rep("public.utf8-plain-text", "42"), rep("public.rtf", "{42}"), rep("public.html", "<td>42</td>"),
            Representation(pbIndex: 0, uti: "public.png", data: makeImageData(width: 10, height: 10)),
        ]
        #expect(try build(reps).kind == .rich)
    }

    @Test(arguments: ["https://example.com/a?b=1", "  http://例子.tw/路徑\n", "HTTPS://EXAMPLE.COM"])
    func singleWebURLIsLink(text: String) throws {
        let clip = try build([rep("public.utf8-plain-text", text)])
        #expect(clip.kind == .link)
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        #expect(clip.title == trimmed)
        #expect(clip.searchText == trimmed)
    }

    @Test(arguments: ["see https://example.com", "https://a.com https://b.com", "ftp://example.com", "https://", "example.com", "mailto:a@b.c"])
    func otherTextIsNotLink(text: String) throws {
        #expect(try build([rep("public.utf8-plain-text", text)]).kind == .text)
    }

    @Test func linkChecksumIgnoresSurroundingWhitespace() throws {
        #expect(try build([rep("public.utf8-plain-text", "https://a.com")]).checksum
            == build([rep("public.utf8-plain-text", " https://a.com\n"), rep("public.url", "https://a.com")]).checksum)
    }

    @Test func linkWithRTFIsStillLink() throws {
        // 從瀏覽器網址列複製通常只有純文字；但有些 app 會附 RTF。網址優先，顯示成連結。
        #expect(try build([rep("public.utf8-plain-text", "https://a.com"), rep("public.rtf", "{a}")]).kind == .link)
    }
}

struct ClipBuilderImageAndFileTests {
    @Test func imageOnlyIsImage() throws {
        let png = makeImageData(width: 640, height: 480)
        let clip = try build([Representation(pbIndex: 0, uti: "public.png", data: png)])
        #expect(clip.kind == .image)
        #expect(clip.title == "640×480")
        #expect(clip.searchText == "")
        let thumbnail = try #require(clip.thumbnail)
        #expect(ImageTools.pixelSize(of: thumbnail) == PixelSize(width: 256, height: 192))
    }

    @Test func imageChecksumUsesFirstImageTypeOnly() throws {
        let png = makeImageData(width: 8, height: 8)
        let a = try build([Representation(pbIndex: 0, uti: "public.png", data: png), rep("public.tiff", "x")])
        let b = try build([Representation(pbIndex: 0, uti: "public.png", data: png), rep("public.tiff", "y")])
        #expect(a.checksum == b.checksum)
        #expect(a.checksum != (try build([rep("public.tiff", "x")])).checksum)
    }

    @Test func undecodableImageGetsGenericTitle() throws {
        let clip = try build([rep("public.tiff", "not really")])
        #expect(clip.kind == .image)
        #expect(clip.title == "")
        #expect(clip.thumbnail == nil)
    }

    @Test func largeImageSkipsThumbnail() throws {
        let png = makeImageData(width: 64, height: 64)
        let builder = ClipBuilder(maxThumbnailPixels: 64 * 64 - 1)
        let clip = try build([Representation(pbIndex: 0, uti: "public.png", data: png)], builder: builder)
        #expect(clip.title == "64×64")
        #expect(clip.thumbnail == nil)
    }

    @Test func largeUncompressedImageStillGetsThumbnail() throws {
        // 預覽程式、照片複製出來的是未壓縮 TIFF：12 MP 就有 48 MB。縮圖要看像素數，不是檔案大小。
        let tiff = makeImageData(width: 3000, height: 2000, type: "public.tiff")
        try #require(tiff.count > 20 * 1024 * 1024)
        let clip = try build([Representation(pbIndex: 0, uti: "public.tiff", data: tiff)])
        let thumbnail = try #require(clip.thumbnail)
        #expect(ImageTools.pixelSize(of: thumbnail) == PixelSize(width: 256, height: 171))
    }

    @Test func singleFileUsesFileName() throws {
        let clip = try build([fileRep("/Users/someone/Desktop/報告.pdf", item: 0), rep("public.utf8-plain-text", "報告.pdf")])
        #expect(clip.kind == .file)
        #expect(clip.title == "報告.pdf")
        #expect(clip.searchText == "報告.pdf\n/Users/someone/Desktop/報告.pdf")
    }

    @Test func multipleFilesAreOneClip() throws {
        let clip = try build([fileRep("/tmp/a.txt", item: 0), fileRep("/tmp/b.txt", item: 1), fileRep("/tmp/c.txt", item: 2)])
        #expect(clip.kind == .file)
        #expect(clip.title == "a.txt", "標題只放第一個檔名（不分語言），檔案數在卡片上算")
        #expect(clip.searchText == "a.txt\n/tmp/a.txt\nb.txt\n/tmp/b.txt\nc.txt\n/tmp/c.txt")
        #expect(clip.representations.count == 3)
    }

    @Test func fileChecksumIgnoresOrder() throws {
        #expect(try build([fileRep("/tmp/a", item: 0), fileRep("/tmp/b", item: 1)]).checksum
            == build([fileRep("/tmp/b", item: 0), fileRep("/tmp/a", item: 1)]).checksum)
    }

    @Test func fileWinsOverImageAndText() throws {
        // Finder 複製圖片檔時會同時給檔案 URL、圖示 TIFF 和檔名文字。
        let reps = [fileRep("/tmp/p.png", item: 0), rep("public.utf8-plain-text", "p.png"), rep("public.tiff", "icon")]
        #expect(try build(reps).kind == .file)
    }

    @Test func distinctKindsWithSameBytesDoNotCollide() throws {
        #expect(try build([rep("public.utf8-plain-text", "x")]).checksum != build([rep("public.png", "x")]).checksum)
    }
}

struct ClipBuilderRejectionTests {
    @Test func emptyIsRejected() {
        #expect(throws: ClipBuildError.empty) { try build([]) }
    }

    @Test func unknownTypesAreRejected() {
        #expect(throws: ClipBuildError.unsupported) { try build([rep("com.example.private", "x")]) }
    }

    @Test func clearedPasteboardsAreRecognized() {
        // 瀏覽器擴充功能清除剪貼簿：Safari 寫空字串，Chrome 寫一個 NUL。
        #expect(throws: ClipBuildError.cleared) { try build([rep("public.utf8-plain-text", "")]) }
        #expect(throws: ClipBuildError.cleared) { try build([rep("public.utf8-plain-text", "\u{0}")]) }
        #expect(throws: ClipBuildError.cleared) {
            try build([rep("public.utf8-plain-text", "\u{0}"), rep("org.chromium.source-url", "https://vault.example")])
        }
    }

    @Test func emptyTextWithRealContentIsNotACleared() throws {
        #expect(try build([rep("public.utf8-plain-text", ""), rep("public.png", "png")]).kind == .image)
        #expect(try build([rep("public.utf8-plain-text", " ")]).kind == .text)
    }

    @Test func tooLargeIsRejected() {
        let builder = ClipBuilder(maxTotalBytes: 10)
        #expect(throws: ClipBuildError.tooLarge(byteSize: 11)) {
            try build([rep("public.utf8-plain-text", "12345"), rep("public.rtf", "123456")], builder: builder)
        }
    }

    @Test func defaultLimitsMatchSpec() {
        #expect(ClipBuilder().maxTotalBytes == 50 * 1024 * 1024)
        #expect(ClipBuilder().maxImageBytes == 200 * 1024 * 1024)
        #expect(ClipBuilder().maxThumbnailPixels == 100_000_000)
    }
}

/// 大照片：Preview 複製 24 MP 照片時 TIFF 就約 96 MB，不能直接丟掉。
struct ClipBuilderLargeImageTests {
    private let tiff = Representation(pbIndex: 0, uti: "public.tiff", data: makeImageData(width: 64, height: 64, type: "public.tiff"))
    private let png = Representation(pbIndex: 0, uti: "public.png", data: makeImageData(width: 64, height: 64))
    private let pdf = Representation(pbIndex: 0, uti: "com.adobe.pdf", data: Data("pdf".utf8))

    /// 上限設在「全部」和「只留 PNG」之間。
    private var builder: ClipBuilder {
        let all = tiff.data.count + png.data.count + pdf.data.count
        return ClipBuilder(maxTotalBytes: all - 1, maxImageBytes: all - 1)
    }

    @Test func overTheLimitKeepsOnlyTheSmallestCopyOfTheSameImage() throws {
        #expect(tiff.data.count > png.data.count)
        let clip = try build([tiff, png, pdf], builder: builder)
        #expect(clip.kind == .image)
        #expect(clip.representations == [png, pdf])
        #expect(clip.checksum == (try build([png, pdf], builder: builder)).checksum)
    }

    @Test func imagesOfDifferentSizesAreNotTreatedAsCopies() {
        // 全尺寸 TIFF 加一張小的 JPEG 預覽：丟掉 TIFF 會只剩小圖，寧可照大小上限處理。
        let preview = Representation(pbIndex: 0, uti: "public.jpeg", data: makeImageData(width: 16, height: 16, type: "public.jpeg"))
        let builder = ClipBuilder(maxTotalBytes: tiff.data.count, maxImageBytes: tiff.data.count)
        #expect(throws: ClipBuildError.tooLarge(byteSize: tiff.data.count + preview.data.count)) {
            try build([tiff, preview], builder: builder)
        }
    }

    @Test func underTheLimitKeepsEveryImageType() throws {
        #expect(try build([tiff, png]).representations == [tiff, png])
    }

    @Test func singleLargeImageIsKeptUpToTheImageLimit() throws {
        let builder = ClipBuilder(maxTotalBytes: 100, maxImageBytes: tiff.data.count)
        let clip = try build([tiff], builder: builder)
        #expect(clip.kind == .image)
        #expect(clip.representations == [tiff])
    }

    @Test func imageOverTheImageLimitIsRejected() {
        let builder = ClipBuilder(maxTotalBytes: 100, maxImageBytes: png.data.count - 1)
        #expect(throws: ClipBuildError.tooLarge(byteSize: png.data.count)) { try build([tiff, png], builder: builder) }
    }

    @Test func textWithAnImageStaysUnderTheGeneralLimit() {
        let builder = ClipBuilder(maxTotalBytes: 100, maxImageBytes: 300)
        let text = rep("public.utf8-plain-text", "cells")
        let big = rep("public.png", String(repeating: "p", count: 200))
        #expect(throws: ClipBuildError.tooLarge(byteSize: 205)) { try build([text, big], builder: builder) }
    }
}
