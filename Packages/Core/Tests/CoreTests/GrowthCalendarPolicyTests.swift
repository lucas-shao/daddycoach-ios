import Algorithms
import Domain
import Wire
import XCTest

final class GrowthCalendarPolicyTests: XCTestCase {
    func testDecember2026StartsOnTuesdayWithMondayLeadingBlank() {
        let month = YearMonth(year: 2026, month: 12)
        XCTAssertEqual(GrowthCalendarPolicy.daysInMonth(month), 31)
        XCTAssertEqual(BusinessCalendar.isoWeekday(GrowthCalendarPolicy.firstDate(of: month)), 2)
        XCTAssertEqual(GrowthCalendarPolicy.leadingBlankCount(for: month), 1)
        XCTAssertEqual(GrowthCalendarPolicy.trailingBlankCount(for: month), 3)
        XCTAssertEqual(GrowthCalendarPolicy.monthTitle(month), "2026 年 12 月")
        XCTAssertEqual(GrowthCalendarPolicy.weekdayHeaders, ["一", "二", "三", "四", "五", "六", "日"])
    }

    func testLeapYearFebruaryHas29DaysAndNonLeapHas28() {
        XCTAssertTrue(GrowthCalendarPolicy.isLeapYear(2024))
        XCTAssertFalse(GrowthCalendarPolicy.isLeapYear(2025))
        XCTAssertFalse(GrowthCalendarPolicy.isLeapYear(2026))
        XCTAssertTrue(GrowthCalendarPolicy.isLeapYear(2000))
        XCTAssertFalse(GrowthCalendarPolicy.isLeapYear(1900))
        XCTAssertEqual(GrowthCalendarPolicy.daysInMonth(YearMonth(year: 2024, month: 2)), 29)
        XCTAssertEqual(GrowthCalendarPolicy.daysInMonth(YearMonth(year: 2025, month: 2)), 28)
        XCTAssertEqual(GrowthCalendarPolicy.daysInMonth(YearMonth(year: 2026, month: 2)), 28)
    }

    func testMonthShiftCrossesYearBoundaries() {
        let december = YearMonth(year: 2026, month: 12)
        XCTAssertEqual(GrowthCalendarPolicy.addingMonths(1, to: december).iso, "2027-01")
        XCTAssertEqual(GrowthCalendarPolicy.addingMonths(-1, to: YearMonth(year: 2027, month: 1)).iso, "2026-12")
        XCTAssertEqual(GrowthCalendarPolicy.addingMonths(-12, to: december).iso, "2025-12")
        XCTAssertEqual(GrowthCalendarPolicy.addingMonths(13, to: december).iso, "2028-01")
    }

    func testGridContainsLeadingBlanksAllMonthDaysAndTrailingBlanks() {
        let month = YearMonth(year: 2026, month: 12)
        let today = BusinessDate(iso: "2026-12-23")!
        let cells = GrowthCalendarPolicy.cells(month: month, days: [], today: today, selected: today)
        XCTAssertEqual(cells.count, 35)
        XCTAssertEqual(cells.prefix(1).compactMap(\.date).count, 0)
        XCTAssertEqual(cells.compactMap(\.date).map(\.iso).first, "2026-12-01")
        XCTAssertEqual(cells.compactMap(\.date).map(\.iso).last, "2026-12-31")
        XCTAssertEqual(cells.compactMap(\.date).count, 31)
        XCTAssertEqual(cells.filter { $0.date == nil }.count, 4)
    }

    func testAugust2026NeedsSixWeeks() {
        let month = YearMonth(year: 2026, month: 8)
        XCTAssertEqual(BusinessCalendar.isoWeekday(GrowthCalendarPolicy.firstDate(of: month)), 6)
        XCTAssertEqual(GrowthCalendarPolicy.leadingBlankCount(for: month), 5)
        XCTAssertEqual(GrowthCalendarPolicy.daysInMonth(month), 31)
        XCTAssertEqual(GrowthCalendarPolicy.trailingBlankCount(for: month), 6)
        let cells = GrowthCalendarPolicy.cells(
            month: month,
            days: [],
            today: BusinessDate(iso: "2026-08-01")!,
            selected: BusinessDate(iso: "2026-08-01")!
        )
        XCTAssertEqual(cells.count, 42)
    }

    func testStatusMappingTodaySelectionAndFutureDots() {
        let month = YearMonth(year: 2026, month: 12)
        let today = BusinessDate(iso: "2026-12-23")!
        let days = [
            CheckInMonthDayDTO(
                businessDate: BusinessDate(iso: "2026-12-22")!,
                status: "completed",
                plannedCount: 3,
                completedCount: 3,
                futurePlanSummary: nil
            ),
            CheckInMonthDayDTO(
                businessDate: BusinessDate(iso: "2026-12-06")!,
                status: "partial",
                plannedCount: 3,
                completedCount: 1,
                futurePlanSummary: nil
            ),
            CheckInMonthDayDTO(
                businessDate: BusinessDate(iso: "2026-12-10")!,
                status: "explained",
                plannedCount: 2,
                completedCount: 0,
                futurePlanSummary: nil
            ),
            CheckInMonthDayDTO(
                businessDate: BusinessDate(iso: "2026-12-04")!,
                status: "rest",
                plannedCount: 0,
                completedCount: 0,
                futurePlanSummary: nil
            ),
            CheckInMonthDayDTO(
                businessDate: BusinessDate(iso: "2026-12-16")!,
                status: "pending",
                plannedCount: 2,
                completedCount: 0,
                futurePlanSummary: nil
            ),
            CheckInMonthDayDTO(
                businessDate: BusinessDate(iso: "2026-12-24")!,
                status: "unplanned",
                plannedCount: 2,
                completedCount: 0,
                futurePlanSummary: .string("钢琴、英文")
            )
        ]
        let cells = GrowthCalendarPolicy.cells(month: month, days: days, today: today, selected: today)
        let models = Dictionary(uniqueKeysWithValues: cells.compactMap { cell -> (String, GrowthCalendarDayModel)? in
            guard case .day(let model) = cell else { return nil }
            return (model.date.iso, model)
        })

        XCTAssertEqual(models["2026-12-22"]?.status, "completed")
        XCTAssertEqual(models["2026-12-06"]?.status, "partial")
        XCTAssertEqual(models["2026-12-10"]?.status, "explained")
        XCTAssertEqual(models["2026-12-04"]?.status, "rest")
        XCTAssertEqual(models["2026-12-16"]?.status, "pending")
        XCTAssertEqual(models["2026-12-23"]?.isToday, true)
        XCTAssertEqual(models["2026-12-23"]?.isSelected, true)
        XCTAssertEqual(models["2026-12-24"]?.isFuture, true)
        XCTAssertEqual(models["2026-12-24"]?.showsPlanDot, true)
        XCTAssertEqual(models["2026-12-01"]?.status, "unplanned")
        XCTAssertEqual(GrowthCalendarPolicy.mappedStatus("nope"), "unplanned")
        XCTAssertEqual(GrowthCalendarPolicy.statusLabel("completed"), "已打卡")
        XCTAssertEqual(GrowthCalendarPolicy.statusLabel("partial"), "部分完成")
        XCTAssertEqual(GrowthCalendarPolicy.statusLabel("explained"), "已说明原因")
        XCTAssertEqual(GrowthCalendarPolicy.statusLabel("rest"), "休息日")
        XCTAssertEqual(GrowthCalendarPolicy.statusLabel("pending"), "未完成")
    }

    func testSelectionSurvivesMonthSwitchAndClampsInvalidDay() {
        let today = BusinessDate(iso: "2026-12-23")!
        let kept = GrowthCalendarPolicy.selectedDate(
            afterShowing: YearMonth(year: 2026, month: 12),
            today: today,
            previous: BusinessDate(iso: "2026-12-10")!
        )
        XCTAssertEqual(kept.iso, "2026-12-10")

        let jumpToToday = GrowthCalendarPolicy.selectedDate(
            afterShowing: YearMonth(year: 2026, month: 12),
            today: today,
            previous: BusinessDate(iso: "2026-11-30")!
        )
        XCTAssertEqual(jumpToToday.iso, "2026-12-23")

        let clamped = GrowthCalendarPolicy.selectedDate(
            afterShowing: YearMonth(year: 2026, month: 2),
            today: today,
            previous: BusinessDate(iso: "2026-01-31")!
        )
        XCTAssertEqual(clamped.iso, "2026-02-28")

        let leapClamp = GrowthCalendarPolicy.selectedDate(
            afterShowing: YearMonth(year: 2024, month: 2),
            today: today,
            previous: BusinessDate(iso: "2024-01-31")!
        )
        XCTAssertEqual(leapClamp.iso, "2024-02-29")

        let firstWhenNoPrevious = GrowthCalendarPolicy.selectedDate(
            afterShowing: YearMonth(year: 2027, month: 1),
            today: today,
            previous: nil
        )
        XCTAssertEqual(firstWhenNoPrevious.iso, "2027-01-01")
    }

    func testAccessibilityIdentifiersAndLabelsAreStable() {
        let date = BusinessDate(iso: "2026-12-23")!
        XCTAssertEqual(GrowthCalendarPolicy.dayAccessibilityIdentifier(date), "growth.calendar.day.2026-12-23")
        XCTAssertEqual(GrowthCalendarPolicy.monthTitleIdentifier, "growth.calendar.monthTitle")
        XCTAssertEqual(GrowthCalendarPolicy.previousMonthIdentifier, "growth.calendar.prevMonth")
        XCTAssertEqual(GrowthCalendarPolicy.nextMonthIdentifier, "growth.calendar.nextMonth")

        let model = GrowthCalendarDayModel(
            date: date,
            status: "completed",
            plannedCount: 3,
            completedCount: 3,
            isToday: true,
            isFuture: false,
            isSelected: true,
            showsPlanDot: false
        )
        XCTAssertEqual(model.accessibilityIdentifier, "growth.calendar.day.2026-12-23")
        XCTAssertTrue(model.accessibilityLabel.contains("12月23日"))
        XCTAssertTrue(model.accessibilityLabel.contains("已打卡"))
        XCTAssertTrue(model.accessibilityLabel.contains("今天"))
        XCTAssertTrue(model.accessibilityLabel.contains("已选中"))
        XCTAssertEqual(GrowthCalendarPolicy.detailDateISO(selected: date), "2026-12-23")
        XCTAssertEqual(
            GrowthCalendarPolicy.selectedDaySummaryTitle(date: date, today: date),
            "12 月 23 日 · 今天"
        )
    }

    func testCheckInsMonthEndpointUsesYearMonthQuery() {
        let endpoint = Endpoints.checkIns(month: YearMonth(year: 2026, month: 12))
        XCTAssertEqual(endpoint.method, "GET")
        XCTAssertEqual(endpoint.path, "/check-ins")
        XCTAssertEqual(endpoint.query["month"], "2026-12")
    }

    func testDecodeMonthPayloadAndIgnoreBlankFutureSummary() throws {
        let json = """
        {
          "month": "2026-12",
          "streakDays": 4,
          "monthCompletedDays": 16,
          "days": [
            { "businessDate": "2026-12-22", "status": "completed", "plannedCount": 3, "completedCount": 3 },
            { "businessDate": "2026-12-27", "status": "unplanned", "futurePlanSummary": null }
          ]
        }
        """.data(using: .utf8)!
        let dto = try JSONDecoder().decode(CheckInMonthDTO.self, from: json)
        XCTAssertEqual(dto.month.iso, "2026-12")
        XCTAssertEqual(dto.streakDays, 4)
        XCTAssertEqual(dto.monthCompletedDays, 16)
        XCTAssertEqual(dto.days.count, 2)
        XCTAssertFalse(GrowthCalendarPolicy.hasFuturePlanSummary(dto.days[1].futurePlanSummary))
        XCTAssertTrue(GrowthCalendarPolicy.hasFuturePlanSummary(.object(["plannedCount": .number(2)])))
    }
}
