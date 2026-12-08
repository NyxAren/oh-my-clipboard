import ClipCore
import Foundation
import Testing
@testable import ClipMac

struct PreviewContentTests {
    @Test func longTextIsTruncated() {
        let text = String(repeating: "字", count: 250_000)
        let content = PreviewContent.make(kind: .text, representations: [Representation(pbIndex: 0, uti: "public.utf8-plain-text", data: Data(text.utf8))])
        guard case .text(let shown) = content else { Issue.record("not text"); return }
        #expect(shown.count == 200_000)
    }

    @Test func richPrefersRTF() {
        let reps = [
            Representation(pbIndex: 0, uti: "public.html", data: Data("<b>x</b>".utf8)),
            Representation(pbIndex: 0, uti: "public.rtf", data: Data("{\\rtf1 x}".utf8)),
            Representation(pbIndex: 0, uti: "public.utf8-plain-text", data: Data("x".utf8)),
        ]
        #expect(PreviewContent.make(kind: .rich, representations: reps) == .rich(Data("{\\rtf1 x}".utf8), uti: "public.rtf"))
    }

    @Test func imagesUseTheFirstImageType() {
        let png = Data([0x89, 0x50])
        let reps = [Representation(pbIndex: 0, uti: "public.utf8-plain-text", data: Data("x".utf8)),
                    Representation(pbIndex: 0, uti: "public.png", data: png)]
        #expect(PreviewContent.make(kind: .image, representations: reps) == .image(png))
    }

    @Test func filesListEveryURL() {
        let reps = [Representation(pbIndex: 0, uti: "public.file-url", data: Data("file:///tmp/a".utf8)),
                    Representation(pbIndex: 1, uti: "public.file-url", data: Data("file:///tmp/b".utf8))]
        #expect(PreviewContent.make(kind: .file, representations: reps)
                == .files([URL(fileURLWithPath: "/tmp/a"), URL(fileURLWithPath: "/tmp/b")]))
    }

    @Test func nothingUsableIsUnavailable() {
        #expect(PreviewContent.make(kind: .image, representations: []) == .unavailable)
    }
}
