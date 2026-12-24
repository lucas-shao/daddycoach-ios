import Foundation

/// EXIF / UIImage 方向 1–8。像素坐标一律落到正向原图。
public enum ImageOrientationCode: Int, Sendable, Hashable, CaseIterable {
    case up = 1
    case upMirrored = 2
    case down = 3
    case downMirrored = 4
    case leftMirrored = 5
    case right = 6
    case rightMirrored = 7
    case left = 8
}

public struct ViewTransform: Hashable, Sendable {
    public var scale: Double
    public var translation: Point2D
    public var anchor: Point2D

    public static let identity = ViewTransform(scale: 1, translation: Point2D(x: 0, y: 0), anchor: Point2D(x: 0, y: 0))

    public init(scale: Double, translation: Point2D, anchor: Point2D) {
        self.scale = scale
        self.translation = translation
        self.anchor = anchor
    }

    /// 显示点 p 经 T 的逆变换回到布局坐标。
    public func inverse(_ point: Point2D) -> Point2D {
        let s = scale == 0 ? 1 : scale
        let x = (point.x - translation.x - anchor.x) / s + anchor.x
        let y = (point.y - translation.y - anchor.y) / s + anchor.y
        return Point2D(x: x, y: y)
    }

    public func apply(_ point: Point2D) -> Point2D {
        let x = (point.x - anchor.x) * scale + anchor.x + translation.x
        let y = (point.y - anchor.y) * scale + anchor.y + translation.y
        return Point2D(x: x, y: y)
    }
}

public enum ImageGeometry {
    /// 方向归一化后的正向尺寸。5–8 会交换宽高。
    public static func uprightSize(rawWidth: Double, rawHeight: Double, orientation: Int) -> (width: Double, height: Double) {
        switch ImageOrientationCode(rawValue: orientation) ?? .up {
        case .leftMirrored, .right, .rightMirrored, .left:
            return (rawHeight, rawWidth)
        default:
            return (rawWidth, rawHeight)
        }
    }

    /// 把带方向的原始像素映射到正向原图像素。
    public static func rawPixelToUpright(
        x: Double,
        y: Double,
        rawWidth: Double,
        rawHeight: Double,
        orientation: Int
    ) -> Point2D {
        let w = rawWidth
        let h = rawHeight
        switch ImageOrientationCode(rawValue: orientation) ?? .up {
        case .up:
            return Point2D(x: x, y: y)
        case .upMirrored:
            return Point2D(x: w - 1 - x, y: y)
        case .down:
            return Point2D(x: w - 1 - x, y: h - 1 - y)
        case .downMirrored:
            return Point2D(x: x, y: h - 1 - y)
        case .leftMirrored:
            return Point2D(x: y, y: x)
        case .right:
            return Point2D(x: h - 1 - y, y: x)
        case .rightMirrored:
            return Point2D(x: h - 1 - y, y: w - 1 - x)
        case .left:
            return Point2D(x: y, y: w - 1 - x)
        }
    }

    public static func photoRectInView(
        imageWidth: Double,
        imageHeight: Double,
        viewWidth: Double,
        viewHeight: Double
    ) -> Rect2D {
        let s = ImageCoordinateMapper.aspectFitScale(
            imageWidth: imageWidth,
            imageHeight: imageHeight,
            viewWidth: viewWidth,
            viewHeight: viewHeight
        )
        let o = ImageCoordinateMapper.aspectFitOffset(
            imageWidth: imageWidth,
            imageHeight: imageHeight,
            viewWidth: viewWidth,
            viewHeight: viewHeight
        )
        return Rect2D(minX: o.x, minY: o.y, maxX: o.x + s * imageWidth, maxY: o.y + s * imageHeight)
    }

    /// 视图坐标 → 正向原图像素。先逆变换缩放平移，再按 aspectFit 去掉留白。
    public static func displayToUprightPixel(
        point: Point2D,
        imageWidth: Double,
        imageHeight: Double,
        viewWidth: Double,
        viewHeight: Double,
        transform: ViewTransform = .identity
    ) -> Point2D {
        let layout = transform.inverse(point)
        let s = ImageCoordinateMapper.aspectFitScale(
            imageWidth: imageWidth,
            imageHeight: imageHeight,
            viewWidth: viewWidth,
            viewHeight: viewHeight
        )
        let o = ImageCoordinateMapper.aspectFitOffset(
            imageWidth: imageWidth,
            imageHeight: imageHeight,
            viewWidth: viewWidth,
            viewHeight: viewHeight
        )
        let scale = s == 0 ? 1 : s
        return Point2D(x: (layout.x - o.x) / scale, y: (layout.y - o.y) / scale)
    }

    public static func uprightPixelToNormalized(pixel: Point2D, imageWidth: Double, imageHeight: Double) -> Point2D {
        Point2D(
            x: imageWidth == 0 ? 0 : pixel.x / imageWidth,
            y: imageHeight == 0 ? 0 : pixel.y / imageHeight
        )
    }

    public static func displayToNormalized(
        point: Point2D,
        imageWidth: Double,
        imageHeight: Double,
        viewWidth: Double,
        viewHeight: Double,
        transform: ViewTransform = .identity
    ) -> Point2D {
        let pixel = displayToUprightPixel(
            point: point,
            imageWidth: imageWidth,
            imageHeight: imageHeight,
            viewWidth: viewWidth,
            viewHeight: viewHeight,
            transform: transform
        )
        return uprightPixelToNormalized(pixel: pixel, imageWidth: imageWidth, imageHeight: imageHeight)
    }

    public static func normalizedToDisplay(
        point: Point2D,
        imageWidth: Double,
        imageHeight: Double,
        viewWidth: Double,
        viewHeight: Double,
        transform: ViewTransform = .identity
    ) -> Point2D {
        let s = ImageCoordinateMapper.aspectFitScale(
            imageWidth: imageWidth,
            imageHeight: imageHeight,
            viewWidth: viewWidth,
            viewHeight: viewHeight
        )
        let o = ImageCoordinateMapper.aspectFitOffset(
            imageWidth: imageWidth,
            imageHeight: imageHeight,
            viewWidth: viewWidth,
            viewHeight: viewHeight
        )
        let layout = Point2D(x: o.x + point.x * imageWidth * s, y: o.y + point.y * imageHeight * s)
        return transform.apply(layout)
    }

    /// 笔画是否真正落在照片内容区，而不是 aspectFit 留白。
    public static func strokeIntersectsPhoto(displayPoints: [Point2D], photoRect: Rect2D) -> Bool {
        let box = SelectionPolicy.boundingBox(displayPoints)
        return box.intersects(photoRect)
    }
}
