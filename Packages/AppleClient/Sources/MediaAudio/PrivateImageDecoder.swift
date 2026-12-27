import Algorithms
import Foundation
import ImageIO
import UIKit

enum PrivateImageDecoder {
    static func decodeThumbnail(data: Data, maxPixelSize: CGFloat, scale: CGFloat) -> UIImage? {
        let sourceOptions: [CFString: Any] = [kCGImageSourceShouldCache: false]
        guard let source = CGImageSourceCreateWithData(data as CFData, sourceOptions as CFDictionary) else {
            return UIImage(data: data)
        }
        let thumbnailOptions: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: max(maxPixelSize, 1)
        ]
        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, thumbnailOptions as CFDictionary) else {
            return UIImage(data: data)
        }
        return UIImage(cgImage: cgImage, scale: max(scale, 1), orientation: .up)
    }

    static func thumbnailMaxPixelSize(requestedPoints: CGFloat?, scale: CGFloat) -> CGFloat {
        let points = ClientPerformancePolicy.dadImageThumbnailPoints(
            requestedPoints: requestedPoints.map(Double.init)
        )
        return CGFloat(ClientPerformancePolicy.thumbnailMaxPixelSize(displayPoints: points, scale: Double(scale)))
    }
}
