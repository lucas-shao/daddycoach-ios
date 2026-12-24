import Foundation

public struct Point2D: Hashable, Sendable, Codable {
    public var x: Double
    public var y: Double
    public init(x: Double, y: Double) {
        self.x = x
        self.y = y
    }
}

public struct Rect2D: Hashable, Sendable {
    public var minX: Double
    public var minY: Double
    public var maxX: Double
    public var maxY: Double

    public var width: Double { max(0, maxX - minX) }
    public var height: Double { max(0, maxY - minY) }
    public var area: Double { width * height }
    public var diagonal: Double { (width * width + height * height).squareRoot() }

    public init(minX: Double, minY: Double, maxX: Double, maxY: Double) {
        self.minX = minX
        self.minY = minY
        self.maxX = maxX
        self.maxY = maxY
    }

    public func intersects(_ other: Rect2D) -> Bool {
        minX < other.maxX && maxX > other.minX && minY < other.maxY && maxY > other.minY
    }

    public func clamped(to bounds: Rect2D) -> Rect2D {
        Rect2D(
            minX: max(minX, bounds.minX),
            minY: max(minY, bounds.minY),
            maxX: min(maxX, bounds.maxX),
            maxY: min(maxY, bounds.maxY)
        )
    }
}

public struct SelectionThresholds: Sendable, Hashable {
    public var minLength: Double
    public var minSide: Double
    public var minBoxArea: Double
    public var closeMin: Double
    public var closeMax: Double
    public var closeDiagonalRatio: Double
    public var minFillRatio: Double

    public static let `default` = SelectionThresholds(
        minLength: 40,
        minSide: 12,
        minBoxArea: 300,
        closeMin: 12,
        closeMax: 36,
        closeDiagonalRatio: 0.15,
        minFillRatio: 0.15
    )
}

public enum SelectionFailure: String, Sendable, Hashable {
    case tooShort
    case tooSmall
    case notClosed
    case notFilled
    case outsidePhoto
    case selfIntersecting

    public var message: String {
        switch self {
        case .tooShort: return "沿着想学的内容画一圈吧"
        case .tooSmall: return "可以圈大一点"
        case .notClosed: return "差一点就圈好啦，再试一次"
        case .notFilled: return "试着把内容圈在里面"
        case .outsidePhoto: return "请圈住照片里的内容"
        case .selfIntersecting: return "轻轻画一圈就可以啦"
        }
    }
}

public struct SelectionEvaluation: Sendable, Hashable {
    public var isValid: Bool
    public var failure: SelectionFailure?
    public var snappedClosed: Bool
    public var boundingBox: Rect2D
}

public enum SelectionPolicy {
    public static func evaluate(
        displayPoints: [Point2D],
        photoRect: Rect2D,
        thresholds: SelectionThresholds = .default
    ) -> SelectionEvaluation {
        let box = boundingBox(displayPoints)
        if displayPoints.count < 3 {
            return SelectionEvaluation(isValid: false, failure: .tooShort, snappedClosed: false, boundingBox: box)
        }
        let length = polylineLength(displayPoints)
        if length < thresholds.minLength {
            return SelectionEvaluation(isValid: false, failure: .tooShort, snappedClosed: false, boundingBox: box)
        }
        if box.width < thresholds.minSide || box.height < thresholds.minSide || box.area < thresholds.minBoxArea {
            return SelectionEvaluation(isValid: false, failure: .tooSmall, snappedClosed: false, boundingBox: box)
        }
        let closeLimit = min(thresholds.closeMax, max(thresholds.closeMin, thresholds.closeDiagonalRatio * box.diagonal))
        let gap = distance(displayPoints.first!, displayPoints.last!)
        if gap > closeLimit {
            return SelectionEvaluation(isValid: false, failure: .notClosed, snappedClosed: false, boundingBox: box)
        }
        var closed = displayPoints
        if gap > 0.5 {
            closed.append(displayPoints.first!)
        }
        if isObviouslySelfIntersecting(closed) {
            return SelectionEvaluation(isValid: false, failure: .selfIntersecting, snappedClosed: true, boundingBox: box)
        }
        let fill = abs(shoelace(closed))
        if box.area <= 0 || fill / box.area < thresholds.minFillRatio {
            return SelectionEvaluation(isValid: false, failure: .notFilled, snappedClosed: true, boundingBox: box)
        }
        if !box.intersects(photoRect) {
            return SelectionEvaluation(isValid: false, failure: .outsidePhoto, snappedClosed: true, boundingBox: box)
        }
        return SelectionEvaluation(isValid: true, failure: nil, snappedClosed: true, boundingBox: box)
    }

    public static func boundingBox(_ points: [Point2D]) -> Rect2D {
        guard let first = points.first else {
            return Rect2D(minX: 0, minY: 0, maxX: 0, maxY: 0)
        }
        var minX = first.x, minY = first.y, maxX = first.x, maxY = first.y
        for p in points.dropFirst() {
            minX = min(minX, p.x)
            minY = min(minY, p.y)
            maxX = max(maxX, p.x)
            maxY = max(maxY, p.y)
        }
        return Rect2D(minX: minX, minY: minY, maxX: maxX, maxY: maxY)
    }

    public static func polylineLength(_ points: [Point2D]) -> Double {
        zip(points, points.dropFirst()).reduce(0) { $0 + distance($1.0, $1.1) }
    }

    public static func distance(_ a: Point2D, _ b: Point2D) -> Double {
        let dx = a.x - b.x
        let dy = a.y - b.y
        return (dx * dx + dy * dy).squareRoot()
    }

    public static func shoelace(_ points: [Point2D]) -> Double {
        guard points.count >= 3 else { return 0 }
        var sum = 0.0
        for i in 0..<points.count {
            let j = (i + 1) % points.count
            sum += points[i].x * points[j].y
            sum -= points[j].x * points[i].y
        }
        return sum / 2
    }

    /// 原图像素外接矩形，每边扩 clamp(5%, 8, 64)，再与原图求交。
    public static func cropRect(normalizedPoints: [Point2D], imageWidth: Double, imageHeight: Double) -> Rect2D {
        let pixels = normalizedPoints.map { Point2D(x: $0.x * imageWidth, y: $0.y * imageHeight) }
        let box = boundingBox(pixels)
        let padX = min(64, max(8, box.width * 0.05))
        let padY = min(64, max(8, box.height * 0.05))
        let expanded = Rect2D(
            minX: floor(box.minX - padX),
            minY: floor(box.minY - padY),
            maxX: ceil(box.maxX + padX),
            maxY: ceil(box.maxY + padY)
        )
        return expanded.clamped(to: Rect2D(minX: 0, minY: 0, maxX: imageWidth, maxY: imageHeight))
    }

    public static func isObviouslySelfIntersecting(_ points: [Point2D]) -> Bool {
        guard points.count >= 4 else { return false }
        let segments = Array(zip(points, points.dropFirst()))
        for i in 0..<segments.count {
            for j in (i + 1)..<segments.count {
                if abs(i - j) <= 1 { continue }
                if i == 0 && j == segments.count - 1 { continue }
                if segmentsIntersect(segments[i].0, segments[i].1, segments[j].0, segments[j].1) {
                    return true
                }
            }
        }
        return false
    }

    private static func segmentsIntersect(_ a: Point2D, _ b: Point2D, _ c: Point2D, _ d: Point2D) -> Bool {
        func orient(_ p: Point2D, _ q: Point2D, _ r: Point2D) -> Double {
            (q.y - p.y) * (r.x - q.x) - (q.x - p.x) * (r.y - q.y)
        }
        let o1 = orient(a, b, c)
        let o2 = orient(a, b, d)
        let o3 = orient(c, d, a)
        let o4 = orient(c, d, b)
        return (o1 * o2 < 0) && (o3 * o4 < 0)
    }
}

public enum ImageCoordinateMapper {
    public static func aspectFitScale(imageWidth: Double, imageHeight: Double, viewWidth: Double, viewHeight: Double) -> Double {
        min(viewWidth / imageWidth, viewHeight / imageHeight)
    }

    public static func aspectFitOffset(imageWidth: Double, imageHeight: Double, viewWidth: Double, viewHeight: Double) -> Point2D {
        let s = aspectFitScale(imageWidth: imageWidth, imageHeight: imageHeight, viewWidth: viewWidth, viewHeight: viewHeight)
        return Point2D(x: (viewWidth - s * imageWidth) / 2, y: (viewHeight - s * imageHeight) / 2)
    }

    public static func displayToNormalized(
        point: Point2D,
        imageWidth: Double,
        imageHeight: Double,
        viewWidth: Double,
        viewHeight: Double
    ) -> Point2D {
        let s = aspectFitScale(imageWidth: imageWidth, imageHeight: imageHeight, viewWidth: viewWidth, viewHeight: viewHeight)
        let o = aspectFitOffset(imageWidth: imageWidth, imageHeight: imageHeight, viewWidth: viewWidth, viewHeight: viewHeight)
        let qx = (point.x - o.x) / s
        let qy = (point.y - o.y) / s
        return Point2D(x: qx / imageWidth, y: qy / imageHeight)
    }
}
