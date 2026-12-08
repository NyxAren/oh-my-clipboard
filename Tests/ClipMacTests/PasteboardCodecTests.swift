import AppKit
import ClipCore
import Testing
@testable import ClipMac

private func rep(_ index: Int, _ uti: String, _ text: String) -> Representation {
    Representation(pbIndex: index, uti: uti, data: Data(text.utf8))
}

/// 延遲提供資料、最後卻沒給的 app。
private final class EmptyProvider: NSObject, NSPasteboardItemDataProvider {
    func pasteboard(_: NSPasteboard?, item _: NSPasteboardItem, provideDataForType _: NSPasteboard.PasteboardType) {}
}

struct PasteboardCodecReadTests {
    @Test func readsEveryTypeOfEveryItemInOrder() {
        // 用系統不會合成或重排的自訂類型驗順序；RTF 之類的標準類型，剪貼簿服務會自己補上衍生類型並重排。
        let pasteboard = makeTestPasteboard()
        let first = NSPasteboardItem()
        first.setData(Data("b".utf8), forType: .init("com.example.b"))
        first.setData(Data("a".utf8), forType: .init("com.example.a"))
        let second = NSPasteboardItem()
        second.setData(Data("y".utf8), forType: .string)
        pasteboard.clearContents()
        pasteboard.writeObjects([first, second])

        #expect(PasteboardCodec.read(pasteboard) == [
            rep(0, "com.example.b", "b"), rep(0, "com.example.a", "a"), rep(1, "public.utf8-plain-text", "y"),
        ])
    }

    @Test func skipsFilePromisesAndTypesWithoutData() {
        let pasteboard = makeTestPasteboard()
        let item = NSPasteboardItem()
        item.setData(Data("meta".utf8), forType: .init("com.apple.NSFilePromiseItemMetaData"))
        item.setData(Data("file:///tmp/x".utf8), forType: .init("com.apple.pasteboard.promised-file-url"))
        item.setDataProvider(EmptyProvider(), forTypes: [.init("com.example.lazy")])
        item.setData(Data("ok".utf8), forType: .string)
        pasteboard.clearContents()
        pasteboard.writeObjects([item])

        #expect(PasteboardCodec.read(pasteboard) == [rep(0, "public.utf8-plain-text", "ok")])
    }

    @Test func emptyPasteboardReadsNothing() {
        let pasteboard = makeTestPasteboard()
        pasteboard.clearContents()
        #expect(PasteboardCodec.read(pasteboard).isEmpty)
    }

    @Test func typesIncludesEveryItemsTypesWithoutReadingData() {
        let pasteboard = makeTestPasteboard()
        let item = NSPasteboardItem()
        item.setData(Data("secret".utf8), forType: .string)
        item.setData(Data(), forType: .init("org.nspasteboard.ConcealedType"))
        pasteboard.clearContents()
        pasteboard.writeObjects([item])

        #expect(PasteboardCodec.types(of: pasteboard).isSuperset(of: ["public.utf8-plain-text", "org.nspasteboard.ConcealedType"]))
    }

    @Test func readsSourceMarkerWhenPresent() {
        let pasteboard = makeTestPasteboard()
        let item = NSPasteboardItem()
        item.setString("x", forType: .string)
        item.setString("com.example.writer", forType: .init("org.nspasteboard.source"))
        pasteboard.clearContents()
        pasteboard.writeObjects([item])
        #expect(PasteboardCodec.declaredSource(of: pasteboard) == "com.example.writer")

        PasteboardWriter.writePlainText("y", to: pasteboard)
        #expect(PasteboardCodec.declaredSource(of: pasteboard) == nil)
    }
}

struct PasteboardCodecWriteTests {
    private func roundTrip(_ reps: [Representation]) -> [Representation] {
        let pasteboard = makeTestPasteboard()
        PasteboardCodec.write(reps, to: pasteboard)
        return PasteboardCodec.read(pasteboard)
    }

    @Test func roundTripsText() {
        let reps = [rep(0, "public.utf8-plain-text", "中文 hello 🧷")]
        #expect(roundTrip(reps) == reps)
    }

    @Test func roundTripsRichText() {
        let reps = [rep(0, "public.rtf", "{\\rtf1 \\b bold}"), rep(0, "public.html", "<b>bold</b>"), rep(0, "public.utf8-plain-text", "bold")]
        let once = roundTrip(reps)
        #expect(reps.allSatisfy(once.contains))
        // 系統會補上 utf16-external-plain-text 並重排；再往返一次要完全一樣，貼回才穩定。
        #expect(roundTrip(once) == once)
    }

    @Test func roundTripsImage() {
        let png = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 4, pixelsHigh: 4, bitsPerSample: 8, samplesPerPixel: 4,
                                   hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
            .representation(using: .png, properties: [:])!
        let reps = [Representation(pbIndex: 0, uti: "public.png", data: png)]
        #expect(roundTrip(reps) == reps)
    }

    @Test func roundTripsMultipleFilesAsSeparateItems() {
        let reps = ["/tmp/a.txt", "/tmp/資料夾/b.txt", "/tmp/c d.txt"].enumerated().map { index, path in
            Representation(pbIndex: index, uti: "public.file-url", data: URL(fileURLWithPath: path).dataRepresentation)
        }
        let pasteboard = makeTestPasteboard()
        PasteboardCodec.write(reps, to: pasteboard)

        #expect(PasteboardCodec.read(pasteboard) == reps)
        let urls = pasteboard.readObjects(forClasses: [NSURL.self]) as? [URL]
        #expect(urls?.map(\.path) == ["/tmp/a.txt", "/tmp/資料夾/b.txt", "/tmp/c d.txt"])
    }

    @Test func returnsChangeCountAndReplacesPreviousContents() {
        let pasteboard = makeTestPasteboard()
        PasteboardWriter.writePlainText("old", to: pasteboard)
        let before = pasteboard.changeCount

        let count = PasteboardCodec.write([rep(0, "public.png", "img")], to: pasteboard)

        #expect(count == pasteboard.changeCount)
        #expect(count > before)
        #expect(pasteboard.string(forType: .string) == nil)
    }

    @Test func plainTextOnlyWritesJustTheText() {
        let pasteboard = makeTestPasteboard()
        PasteboardCodec.write([rep(0, "public.rtf", "{r}"), rep(0, "public.utf8-plain-text", "plain")], to: pasteboard, plainTextOnly: true)
        #expect(PasteboardCodec.read(pasteboard) == [rep(0, "public.utf8-plain-text", "plain")])
    }

    @Test func plainTextOnlyFallsBackToEverythingWhenThereIsNoText() {
        let reps = [rep(0, "public.png", "img")]
        let pasteboard = makeTestPasteboard()
        PasteboardCodec.write(reps, to: pasteboard, plainTextOnly: true)
        #expect(PasteboardCodec.read(pasteboard) == reps)
    }
}
