import Algorithms
import Domain
import XCTest

final class SelectionAndReminderTests: XCTestCase {
    func testValidCirclePasses() {
        let points = circle(center: Point2D(x: 80, y: 80), radius: 30, count: 24)
        let photo = Rect2D(minX: 0, minY: 0, maxX: 200, maxY: 200)
        let result = SelectionPolicy.evaluate(displayPoints: points, photoRect: photo)
        XCTAssertTrue(result.isValid)
        XCTAssertNil(result.failure)
    }

    func testTooShortTooSmallAndOpenPath() {
        let photo = Rect2D(minX: 0, minY: 0, maxX: 200, maxY: 200)
        let short = [Point2D(x: 10, y: 10), Point2D(x: 20, y: 12), Point2D(x: 18, y: 10)]
        XCTAssertEqual(SelectionPolicy.evaluate(displayPoints: short, photoRect: photo).failure, .tooShort)

        let small = circle(center: Point2D(x: 20, y: 20), radius: 4, count: 16)
        let smallResult = SelectionPolicy.evaluate(displayPoints: small, photoRect: photo)
        XCTAssertTrue(smallResult.failure == .tooSmall || smallResult.failure == .tooShort)

        var open = circle(center: Point2D(x: 80, y: 80), radius: 30, count: 24)
        open.removeLast()
        open[open.count - 1] = Point2D(x: 80, y: 20)
        // force a large gap
        open = Array(open.prefix(12))
        let openResult = SelectionPolicy.evaluate(displayPoints: open, photoRect: photo)
        XCTAssertEqual(openResult.failure, .notClosed)
    }

    func testOutsidePhotoRejected() {
        let points = circle(center: Point2D(x: 400, y: 400), radius: 30, count: 24)
        let photo = Rect2D(minX: 0, minY: 0, maxX: 200, maxY: 200)
        XCTAssertEqual(SelectionPolicy.evaluate(displayPoints: points, photoRect: photo).failure, .outsidePhoto)
    }

    func testCropPaddingClampedToImage() {
        let points = [Point2D(x: 0.0, y: 0.0), Point2D(x: 0.1, y: 0.0), Point2D(x: 0.1, y: 0.1), Point2D(x: 0.0, y: 0.1)]
        let rect = SelectionPolicy.cropRect(normalizedPoints: points, imageWidth: 1000, imageHeight: 800)
        XCTAssertGreaterThanOrEqual(rect.minX, 0)
        XCTAssertGreaterThanOrEqual(rect.minY, 0)
        XCTAssertLessThanOrEqual(rect.maxX, 1000)
        XCTAssertLessThanOrEqual(rect.maxY, 800)
        XCTAssertGreaterThan(rect.width, 100)
    }

    func testNormalizedRoundTripCenter() {
        let normalized = ImageCoordinateMapper.displayToNormalized(
            point: Point2D(x: 100, y: 50),
            imageWidth: 200,
            imageHeight: 100,
            viewWidth: 200,
            viewHeight: 100
        )
        XCTAssertEqual(normalized.x, 0.5, accuracy: 0.0001)
        XCTAssertEqual(normalized.y, 0.5, accuracy: 0.0001)
    }

    func testReminderPlansFourteenDaysAndSkipsRest() {
        var comps = DateComponents()
        comps.year = 2026
        comps.month = 12
        comps.day = 24
        comps.hour = 10
        comps.timeZone = BusinessCalendar.timeZone
        let now = BusinessCalendar.calendar.date(from: comps)!
        let today = BusinessCalendar.businessDate(from: now)
        var days: [DayPlanSnapshot] = []
        for offset in 0..<14 {
            let date = BusinessCalendar.addingDays(offset, to: today)
            days.append(
                DayPlanSnapshot(
                    date: date,
                    hasFormalPlan: true,
                    isRestDay: offset == 3,
                    unfinishedUnexplainedCount: 2,
                    visiblePlanItemCount: 2
                )
            )
        }
        let planned = ReminderPlanner.plan(now: now, preferences: ReminderPreferences(), days: days)
        XCTAssertFalse(planned.contains(where: { $0.date == BusinessCalendar.addingDays(3, to: today) }))
        XCTAssertTrue(planned.contains(where: { $0.identifier == "dc.plan.2026-12-24.1" }))
        XCTAssertEqual(planned.first?.body, ProductCopy.reminderLockScreen)
        XCTAssertEqual(planned.first?.intent, "todayPending")
        XCTAssertLessThanOrEqual(Set(planned.map(\.date)).count, 13)
    }

    func testFutureRemindersCountAllVisiblePlanItems() {
        var comps = DateComponents()
        comps.year = 2026
        comps.month = 12
        comps.day = 24
        comps.hour = 10
        comps.timeZone = BusinessCalendar.timeZone
        let now = BusinessCalendar.calendar.date(from: comps)!
        let today = BusinessCalendar.businessDate(from: now)
        let future = BusinessCalendar.addingDays(1, to: today)
        let days = [
            DayPlanSnapshot(
                date: today,
                hasFormalPlan: true,
                isRestDay: false,
                unfinishedUnexplainedCount: 1,
                visiblePlanItemCount: 3
            ),
            DayPlanSnapshot(
                date: future,
                hasFormalPlan: true,
                isRestDay: false,
                unfinishedUnexplainedCount: 0,
                visiblePlanItemCount: 3
            ),
            DayPlanSnapshot(
                date: BusinessCalendar.addingDays(2, to: today),
                hasFormalPlan: true,
                isRestDay: false,
                unfinishedUnexplainedCount: 0,
                visiblePlanItemCount: 0
            )
        ]
        let planned = ReminderPlanner.plan(now: now, preferences: ReminderPreferences(), days: days)
        XCTAssertTrue(planned.contains(where: { $0.date == future }))
        XCTAssertFalse(planned.contains(where: { $0.date == BusinessCalendar.addingDays(2, to: today) }))
    }

    func testDisabledRemindersProduceEmptySet() {
        let planned = ReminderPlanner.plan(
            now: Date(),
            preferences: ReminderPreferences(enabled: false),
            days: []
        )
        XCTAssertTrue(planned.isEmpty)
    }

    private func circle(center: Point2D, radius: Double, count: Int) -> [Point2D] {
        (0...count).map { i in
            let angle = Double(i) / Double(count) * Double.pi * 2
            return Point2D(x: center.x + cos(angle) * radius, y: center.y + sin(angle) * radius)
        }
    }
}
