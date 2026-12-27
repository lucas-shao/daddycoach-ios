import Domain
import Foundation
import Wire

/// 月历格子：空白占位或当月某一天。
public enum GrowthCalendarCell: Hashable, Sendable {
    case blank(index: Int)
    case day(GrowthCalendarDayModel)

    public var date: BusinessDate? {
        if case .day(let model) = self { return model.date }
        return nil
    }

    public var accessibilityIdentifier: String? {
        switch self {
        case .blank:
            return nil
        case .day(let model):
            return model.accessibilityIdentifier
        }
    }
}

public struct GrowthCalendarDayModel: Hashable, Sendable {
    public var date: BusinessDate
    public var status: String
    public var plannedCount: Int
    public var completedCount: Int
    public var isToday: Bool
    public var isFuture: Bool
    public var isSelected: Bool
    public var showsPlanDot: Bool

    public init(
        date: BusinessDate,
        status: String,
        plannedCount: Int,
        completedCount: Int,
        isToday: Bool,
        isFuture: Bool,
        isSelected: Bool,
        showsPlanDot: Bool
    ) {
        self.date = date
        self.status = status
        self.plannedCount = plannedCount
        self.completedCount = completedCount
        self.isToday = isToday
        self.isFuture = isFuture
        self.isSelected = isSelected
        self.showsPlanDot = showsPlanDot
    }

    public var accessibilityIdentifier: String {
        GrowthCalendarPolicy.dayAccessibilityIdentifier(date)
    }

    public var accessibilityLabel: String {
        GrowthCalendarPolicy.accessibilityLabel(for: self)
    }
}

/// 打卡月历：起止偏移、每月天数、月份切换、选中日与状态映射。
public enum GrowthCalendarPolicy {
    public static let weekdayHeaders = ["一", "二", "三", "四", "五", "六", "日"]
    public static let monthTitleIdentifier = "growth.calendar.monthTitle"
    public static let previousMonthIdentifier = "growth.calendar.prevMonth"
    public static let nextMonthIdentifier = "growth.calendar.nextMonth"
    public static let detailButtonIdentifier = "growth.calendar.detailButton"

    public static func monthTitle(_ month: YearMonth) -> String {
        "\(month.year) 年 \(month.month) 月"
    }

    public static func dayAccessibilityIdentifier(_ date: BusinessDate) -> String {
        "growth.calendar.day.\(date.iso)"
    }

    public static func isLeapYear(_ year: Int) -> Bool {
        (year % 4 == 0 && year % 100 != 0) || (year % 400 == 0)
    }

    public static func daysInMonth(_ month: YearMonth) -> Int {
        switch month.month {
        case 1, 3, 5, 7, 8, 10, 12:
            return 31
        case 4, 6, 9, 11:
            return 30
        case 2:
            return isLeapYear(month.year) ? 29 : 28
        default:
            return 0
        }
    }

    public static func addingMonths(_ delta: Int, to month: YearMonth) -> YearMonth {
        let total = month.year * 12 + (month.month - 1) + delta
        let year = total >= 0 ? total / 12 : (total - 11) / 12
        let monthIndex = ((total % 12) + 12) % 12
        return YearMonth(year: year, month: monthIndex + 1)
    }

    public static func firstDate(of month: YearMonth) -> BusinessDate {
        BusinessDate(year: month.year, month: month.month, day: 1)
    }

    public static func lastDate(of month: YearMonth) -> BusinessDate {
        BusinessDate(year: month.year, month: month.month, day: max(daysInMonth(month), 1))
    }

    /// 周一为第一列时，月初前面需要补的空白格数。
    public static func leadingBlankCount(for month: YearMonth) -> Int {
        BusinessCalendar.isoWeekday(firstDate(of: month)) - 1
    }

    public static func trailingBlankCount(for month: YearMonth) -> Int {
        let filled = leadingBlankCount(for: month) + daysInMonth(month)
        let remainder = filled % 7
        return remainder == 0 ? 0 : 7 - remainder
    }

    public static func datesInMonth(_ month: YearMonth) -> [BusinessDate] {
        let count = daysInMonth(month)
        guard count > 0 else { return [] }
        return (1...count).map { BusinessDate(year: month.year, month: month.month, day: $0) }
    }

    /// 切月后：新月份包含今天则选今天，否则选该月 1 日。
    public static func selectedDate(
        afterShowing month: YearMonth,
        today: BusinessDate,
        previous: BusinessDate? = nil
    ) -> BusinessDate {
        _ = previous
        if today.year == month.year, today.month == month.month {
            return today
        }
        return firstDate(of: month)
    }

    public static func month(containing date: BusinessDate) -> YearMonth {
        YearMonth(year: date.year, month: date.month)
    }

    public static func mappedStatus(_ raw: String?) -> String {
        guard let raw, CheckInStatus(rawValue: raw) != nil else {
            return CheckInStatus.unplanned.rawValue
        }
        return raw
    }

    public static func statusLabel(_ status: String) -> String {
        switch mappedStatus(status) {
        case CheckInStatus.completed.rawValue: return "已打卡"
        case CheckInStatus.partial.rawValue: return "部分完成"
        case CheckInStatus.pending.rawValue, CheckInStatus.explained.rawValue: return "未完成"
        case CheckInStatus.rest.rawValue: return "休息日"
        case CheckInStatus.unplanned.rawValue: return "未排期"
        default: return GrowthDailyDetailPolicy.checkInStatusLabel(mappedStatus(status))
        }
    }

    public static func cells(
        month: YearMonth,
        days: [CheckInMonthDayDTO],
        today: BusinessDate,
        selected: BusinessDate
    ) -> [GrowthCalendarCell] {
        var byDate: [String: CheckInMonthDayDTO] = [:]
        for day in days {
            byDate[day.businessDate.iso] = day
        }

        var cells: [GrowthCalendarCell] = []
        let leading = leadingBlankCount(for: month)
        for index in 0..<leading {
            cells.append(.blank(index: index))
        }

        for date in datesInMonth(month) {
            let dto = byDate[date.iso]
            let status = mappedStatus(dto?.status)
            let planned = dto?.plannedCount ?? 0
            let completed = dto?.completedCount ?? 0
            let isFuture = date > today
            cells.append(
                .day(
                    GrowthCalendarDayModel(
                        date: date,
                        status: status,
                        plannedCount: planned,
                        completedCount: completed,
                        isToday: date == today,
                        isFuture: isFuture,
                        isSelected: date == selected,
                        showsPlanDot: isFuture && (planned > 0 || hasFuturePlanSummary(dto?.futurePlanSummary))
                    )
                )
            )
        }

        let trailing = trailingBlankCount(for: month)
        let trailingStart = leading + daysInMonth(month)
        for offset in 0..<trailing {
            cells.append(.blank(index: trailingStart + offset))
        }
        return cells
    }

    public static func accessibilityLabel(for model: GrowthCalendarDayModel) -> String {
        var parts = [
            "\(model.date.month)月\(model.date.day)日",
            statusLabel(model.status)
        ]
        if model.isToday { parts.append("今天") }
        if model.isSelected { parts.append("已选中") }
        if model.isFuture { parts.append("未来日期") }
        if model.plannedCount > 0 {
            parts.append("计划 \(model.completedCount)/\(model.plannedCount)")
        }
        return parts.joined(separator: "，")
    }

    public static func selectedDaySummaryTitle(date: BusinessDate, today: BusinessDate) -> String {
        if date == today {
            return "\(date.month) 月 \(date.day) 日 · 今天"
        }
        return "\(date.month) 月 \(date.day) 日 · \(BusinessCalendar.weekdayLabel(date))"
    }

    public static func detailDateISO(selected: BusinessDate) -> String {
        selected.iso
    }

    public static func hasFuturePlanSummary(_ value: JSONValue?) -> Bool {
        guard let value else { return false }
        switch value {
        case .null:
            return false
        case .string(let text):
            return !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case .array(let items):
            return !items.isEmpty
        case .object(let object):
            return !object.isEmpty
        case .number, .bool:
            return true
        }
    }
}
