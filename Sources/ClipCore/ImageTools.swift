import CoreGraphics
import Foundation
import ImageIO

/// 圖片的像素尺寸（已套用 EXIF 方向，也就是使用者看到的寬高）。
public struct PixelSize: Equatable, Sendable {
    public let width: Int
    public let height: Int

    public init(width: Int, height: Int) {
        self.width = width
        self.height = height
    }
}

/// 只用 ImageIO 處理剪貼簿圖片：讀尺寸、做縮圖。不解碼整張圖。
public enum ImageTools {
    /// 縮圖最長邊的像素上限。
    public static let thumbnailMaxPixels = 256

    public static func pixelSize(of data: Data) -> PixelSize? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = properties[kCGImagePropertyPixelWidth] as? Int,
              let height = properties[kCGImagePropertyPixelHeight] as? Int
        else { return nil }
        // EXIF 方向 5…8 代表旋轉 90°，寬高要對調。
        let orientation = properties[kCGImagePropertyOrientation] as? Int ?? 1
        return (5...8).contains(orientation)
            ? PixelSize(width: height, height: width)
            : PixelSize(width: width, height: height)
    }

    /// 最長邊縮到 ``thumbnailMaxPixels`` 以內的 PNG；小圖不放大。不是圖片時回傳 nil。
    public static func thumbnail(of data: Data) -> Data? {
        guard let size = pixelSize(of: data),
              let source = CGImageSourceCreateWithData(data as CFData, nil)
        else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: min(thumbnailMaxPixels, max(size.width, size.height)),
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }

        let output = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(output, "public.png" as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(destination, image, nil)
        guard CGImageDestinationFinalize(destination) else { return nil }
        return output as Data
    }
}
