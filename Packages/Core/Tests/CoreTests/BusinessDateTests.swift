import Domain
import XCTest

final class BusinessDateTests: XCTestCase {
    func testISORoundTrip() {
        let date = BusinessDate(iso: "2026-12-23")
        XCTAssertEqual(date?.iso, "2026-12-23")
        XCTAssertEqual(YearMonth(iso: "2026-12")?.iso, "2026-12")
    }

    func testMondayWeekStartAcrossYear() {
        let sunday = BusinessDate(iso: "2027-01-03")!
        XCTAssertEqual(BusinessCalendar.isoWeekday(sunday), 7)
        XCTAssertEqual(BusinessCalendar.weekStart(containing: sunday).iso, "2026-12-28")
        let monday = BusinessDate(iso: "2026-12-28")!
        XCTAssertEqual(BusinessCalendar.weekStart(containing: monday).iso, "2026-12-28")
        XCTAssertEqual(BusinessCalendar.weekDates(starting: monday).map(\.iso).last, "2027-01-03")
    }

    func testShanghaiMidnightBoundary() {
        var comps = DateComponents()
        comps.year = 2026
        comps.month = 12
        comps.day = 23
        comps.hour = 23
        comps.minute = 59
        comps.timeZone = BusinessCalendar.timeZone
        let before = BusinessCalendar.calendar.date(from: comps)!
        XCTAssertEqual(BusinessCalendar.businessDate(from: before).iso, "2026-12-23")

        comps.day = 24
        comps.hour = 0
        comps.minute = 0
        let after = BusinessCalendar.calendar.date(from: comps)!
        XCTAssertEqual(BusinessCalendar.businessDate(from: after).iso, "2026-12-24")
    }
}
