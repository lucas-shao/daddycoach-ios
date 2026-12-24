import Algorithms
import Foundation
import ImageIO
import UIKit
import UniformTypeIdentifiers

public enum ImageCropper {
    public static func orientationCode(_ image: UIImage) -> Int {
        switch image.imageOrientation {
        case .up: return 1
        case .upMirrored: return 2
        case .down: return 3
        case .downMirrored: return 4
        case .leftMirrored: return 5
        case .right: return 6
        case .rightMirrored: return 7
        case .left: return 8
        @unknown default: return 1
        }
    }

    /// 把方向烤进像素，得到正向原图。
    public static func normalizedUp(_ image: UIImage) -> UIImage {
        if image.imageOrientation == .up { return image }
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: image.size, format: format)
        return renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: image.size))
        }
    }

    public static func cropJPEG(
        image: UIImage,
        normalizedPoints: [Point2D],
        quality: CGFloat = 0.85
    ) -> Data? {
        let upright = normalizedUp(image)
        guard let cgImage = upright.cgImage else { return nil }
        let width = Double(cgImage.width)
        let height = Double(cgImage.height)
        let rect = SelectionPolicy.cropRect(normalizedPoints: normalizedPoints, imageWidth: width, imageHeight: height)
        let crop = CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: rect.height).integral
        guard crop.width >= 1, crop.height >= 1, let cropped = cgImage.cropping(to: crop) else { return nil }
        return jpegDataWithoutMetadata(cropped, quality: quality)
    }

    public static func jpegDataWithoutMetadata(_ image: CGImage, quality: CGFloat) -> Data? {
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil) else {
            return nil
        }
        let options: [CFString: Any] = [
            kCGImageDestinationLossyCompressionQuality: quality
        ]
        CGImageDestinationAddImage(destination, image, options as CFDictionary)
        guard CGImageDestinationFinalize(destination) else { return nil }
        return data as Data
    }
}
