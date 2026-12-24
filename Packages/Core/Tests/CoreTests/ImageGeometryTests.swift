import Algorithms
import XCTest

final class ImageGeometryTests: XCTestCase {
    func testEightOrientationsMapCornersAndSwapSize() {
        let rawW = 4.0
        let rawH = 2.0
        let samples: [(Int, Double, Double)] = [
            (1, rawW, rawH),
            (2, rawW, rawH),
            (3, rawW, rawH),
            (4, rawW, rawH),
            (5, rawH, rawW),
            (6, rawH, rawW),
            (7, rawH, rawW),
            (8, rawH, rawW)
        ]
        for (orientation, width, height) in samples {
            let size = ImageGeometry.uprightSize(rawWidth: rawW, rawHeight: rawH, orientation: orientation)
            XCTAssertEqual(size.width, width)
            XCTAssertEqual(size.height, height)
            let mapped = ImageGeometry.rawPixelToUpright(x: 0, y: 0, rawWidth: rawW, rawHeight: rawH, orientation: orientation)
            XCTAssertGreaterThanOrEqual(mapped.x, -0.001)
            XCTAssertGreaterThanOrEqual(mapped.y, -0.001)
            XCTAssertLessThanOrEqual(mapped.x, width)
            XCTAssertLessThanOrEqual(mapped.y, height)
        }
        XCTAssertEqual(ImageGeometry.rawPixelToUpright(x: 0, y: 0, rawWidth: 4, rawHeight: 2, orientation: 1), Point2D(x: 0, y: 0))
        XCTAssertEqual(ImageGeometry.rawPixelToUpright(x: 0, y: 0, rawWidth: 4, rawHeight: 2, orientation: 3), Point2D(x: 3, y: 1))
        XCTAssertEqual(ImageGeometry.rawPixelToUpright(x: 0, y: 0, rawWidth: 4, rawHeight: 2, orientation: 6), Point2D(x: 1, y: 0))
        XCTAssertEqual(ImageGeometry.rawPixelToUpright(x: 0, y: 0, rawWidth: 4, rawHeight: 2, orientation: 8), Point2D(x: 0, y: 3))
    }

    func testAspectFitLetterboxAndRoundTripWithZoom() {
        let imageW = 200.0
        let imageH = 100.0
        let viewW = 200.0
        let viewH = 200.0
        let photo = ImageGeometry.photoRectInView(imageWidth: imageW, imageHeight: imageH, viewWidth: viewW, viewHeight: viewH)
        XCTAssertEqual(photo.minY, 50, accuracy: 0.001)
        XCTAssertEqual(photo.height, 100, accuracy: 0.001)

        let center = Point2D(x: 100, y: 100)
        let normalized = ImageGeometry.displayToNormalized(
            point: center,
            imageWidth: imageW,
            imageHeight: imageH,
            viewWidth: viewW,
            viewHeight: viewH
        )
        XCTAssertEqual(normalized.x, 0.5, accuracy: 0.0001)
        XCTAssertEqual(normalized.y, 0.5, accuracy: 0.0001)

        let transform = ViewTransform(scale: 2, translation: Point2D(x: 10, y: -6), anchor: Point2D(x: 100, y: 100))
        let display = ImageGeometry.normalizedToDisplay(
            point: Point2D(x: 0.25, y: 0.75),
            imageWidth: imageW,
            imageHeight: imageH,
            viewWidth: viewW,
            viewHeight: viewH,
            transform: transform
        )
        let back = ImageGeometry.displayToNormalized(
            point: display,
            imageWidth: imageW,
            imageHeight: imageH,
            viewWidth: viewW,
            viewHeight: viewH,
            transform: transform
        )
        XCTAssertEqual(back.x, 0.25, accuracy: 0.0001)
        XCTAssertEqual(back.y, 0.75, accuracy: 0.0001)
    }

    func testStrokeOutsideLetterboxDoesNotIntersectPhoto() {
        let photo = ImageGeometry.photoRectInView(imageWidth: 200, imageHeight: 100, viewWidth: 200, viewHeight: 200)
        let points = [Point2D(x: 10, y: 10), Point2D(x: 40, y: 12), Point2D(x: 20, y: 30)]
        XCTAssertFalse(ImageGeometry.strokeIntersectsPhoto(displayPoints: points, photoRect: photo))
        let inside = [Point2D(x: 40, y: 80), Point2D(x: 90, y: 90), Point2D(x: 70, y: 120)]
        XCTAssertTrue(ImageGeometry.strokeIntersectsPhoto(displayPoints: inside, photoRect: photo))
    }
}
