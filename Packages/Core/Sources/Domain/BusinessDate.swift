import Foundation

/// 业务日，公历 Asia/Shanghai，格式 YYYY-MM-DD。日界左闭右开，周一开周。
public struct BusinessDate: Hashable, Codable, Sendable, Comparable, CustomStringConvertible {
    public let year: Int
    public let month: Int
    public let day: Int

    public init(year: Int, month: Int, day: Int) {
        self.year = year
        self.month = month
        self.day = day
    }

    public init?(iso: String) {
        let parts = iso.split(separator: "-")
        guard parts.count == 3,
              let y = Int(parts[0]),
              let m = Int(parts[1]),
              let d = Int(parts[2]),
              (1...12).contains(m),
              (1...31).contains(d)
        else { return nil }
        self.init(year: y, month: m, day: d)
    }

    public var iso: String {
        String(format: "%04d-%02d-%02d", year, month, day)
    }

    public var description: String { iso }

    public static func < (lhs: BusinessDate, rhs: BusinessDate) -> Bool {
        if lhs.year != rhs.year { return lhs.year < rhs.year }
        if lhs.month != rhs.month { return lhs.month < rhs.month }
        return lhs.day < rhs.day
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = try container.decode(String.self)
        guard let parsed = BusinessDate(iso: raw) else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Invalid business date \(raw)")
        }
        self = parsed
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(iso)
    }
}

public struct YearMonth: Hashable, Codable, Sendable, CustomStringConvertible {
    public let year: Int
    public let month: Int

    public init(year: Int, month: Int) {
        self.year = year
        self.month = month
    }

    public init?(iso: String) {
        let parts = iso.split(separator: "-")
        guard parts.count == 2, let y = Int(parts[0]), let m = Int(parts[1]), (1...12).contains(m) else {
            return nil
        }
        self.init(year: y, month: m)
    }

    public var iso: String { String(format: "%04d-%02d", year, month) }
    public var description: String { iso }

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = try container.decode(String.self)
        guard let parsed = YearMonth(iso: raw) else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Invalid month \(raw)")
        }
        self = parsed
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(iso)
    }
}

public enum BusinessCalendar {
    public static let timeZoneIdentifier = "Asia/Shanghai"

    public static var timeZone: TimeZone {
        TimeZone(identifier: timeZoneIdentifier) ?? TimeZone(secondsFromGMT: 8 * 3600)!
    }

    public static var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        calendar.locale = Locale(identifier: "zh_CN")
        calendar.firstWeekday = 2 // Monday
        return calendar
    }

    public static func businessDate(from instant: Date) -> BusinessDate {
        let comps = calendar.dateComponents([.year, .month, .day], from: instant)
        return BusinessDate(year: comps.year ?? 1970, month: comps.month ?? 1, day: comps.day ?? 1)
    }

    public static func startOfDay(_ date: BusinessDate) -> Date {
        var comps = DateComponents()
        comps.year = date.year
        comps.month = date.month
        comps.day = date.day
        comps.hour = 0
        comps.minute = 0
        comps.second = 0
        return calendar.date(from: comps) ?? Date(timeIntervalSince1970: 0)
    }

    public static func addingDays(_ days: Int, to date: BusinessDate) -> BusinessDate {
        let start = startOfDay(date)
        let next = calendar.date(byAdding: .day, value: days, to: start) ?? start
        return businessDate(from: next)
    }

    /// ISO weekday: 1 = Monday ... 7 = Sunday
    public static func isoWeekday(_ date: BusinessDate) -> Int {
        let weekday = calendar.component(.weekday, from: startOfDay(date))
        // Calendar weekday: 1 = Sunday
        return weekday == 1 ? 7 : weekday - 1
    }

    public static func weekStart(containing date: BusinessDate) -> BusinessDate {
        addingDays(-(isoWeekday(date) - 1), to: date)
    }

    public static func weekDates(starting weekStart: BusinessDate) -> [BusinessDate] {
        (0..<7).map { addingDays($0, to: weekStart) }
    }

    public static func weekdayLabel(_ date: BusinessDate) -> String {
        ["周一", "周二", "周三", "周四", "周五", "周六", "周日"][isoWeekday(date) - 1]
    }

    public static func shortMonthDay(_ date: BusinessDate) -> String {
        String(format: "%02d.%02d", date.month, date.day)
    }
}

public protocol Clock: Sendable {
    func now() -> Date
}

public struct SystemClock: Clock {
    public init() {}
    public func now() -> Date { Date() }
}

public struct FixedClock: Clock {
    public let instant: Date
    public init(_ instant: Date) { self.instant = instant }
    public func now() -> Date { instant }
}
