import CoreGraphics
import Foundation
import ImageIO
import Testing
@testable import ClipCore

private func pngSize(_ data: Data) -> PixelSize? {
    guard let source = CGImageSourceCreateWithData(data as CFData, nil),
          CGImageSourceGetType(source) as String? == "public.png" else { return nil }
    return ImageTools.pixelSize(of: data)
}

struct ImageToolsTests {
    @Test(arguments: ["public.png", "public.jpeg", "public.tiff"])
    func readsPixelSize(type: String) {
        #expect(ImageTools.pixelSize(of: makeImageData(width: 640, height: 480, type: type)) == PixelSize(width: 640, height: 480))
    }

    @Test func pixelSizeFollowsOrientation() {
        let rotated = makeImageData(width: 640, height: 480, type: "public.jpeg", orientation: 6)
        #expect(ImageTools.pixelSize(of: rotated) == PixelSize(width: 480, height: 640))
    }

    @Test func pixelSizeOfGarbageIsNil() {
        #expect(ImageTools.pixelSize(of: Data("not an image".utf8)) == nil)
        #expect(ImageTools.pixelSize(of: Data()) == nil)
    }

    @Test func thumbnailFitsLongestEdgeAsPNG() throws {
        let thumbnail = try #require(ImageTools.thumbnail(of: makeImageData(width: 1000, height: 500, type: "public.jpeg")))
        #expect(pngSize(thumbnail) == PixelSize(width: 256, height: 128))
    }

    @Test func thumbnailDoesNotUpscaleSmallImages() throws {
        let thumbnail = try #require(ImageTools.thumbnail(of: makeImageData(width: 100, height: 40)))
        #expect(pngSize(thumbnail) == PixelSize(width: 100, height: 40))
    }

    @Test func thumbnailAppliesOrientation() throws {
        let rotated = makeImageData(width: 1000, height: 500, type: "public.jpeg", orientation: 6)
        let thumbnail = try #require(ImageTools.thumbnail(of: rotated))
        #expect(pngSize(thumbnail) == PixelSize(width: 128, height: 256))
    }

    @Test func thumbnailOfGarbageIsNil() {
        #expect(ImageTools.thumbnail(of: Data("nope".utf8)) == nil)
    }
}
