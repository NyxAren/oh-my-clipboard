import CoreGraphics
import Foundation
import ImageIO

/// 產生一張 width×height 的純色圖片，編碼成指定的 UTI（public.png、public.jpeg、public.tiff…）。
func makeImageData(width: Int, height: Int, type: String = "public.png", orientation: Int? = nil) -> Data {
    let context = CGContext(
        data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!
    context.setFillColor(red: 0.2, green: 0.5, blue: 0.9, alpha: 1)
    context.fill(CGRect(x: 0, y: 0, width: width, height: height))
    let image = context.makeImage()!

    let data = NSMutableData()
    let destination = CGImageDestinationCreateWithData(data, type as CFString, 1, nil)!
    let properties = orientation.map { [kCGImagePropertyOrientation: $0] as CFDictionary }
    CGImageDestinationAddImage(destination, image, properties)
    CGImageDestinationFinalize(destination)
    return data as Data
}
