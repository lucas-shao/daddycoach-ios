import Domain
import Foundation
import Wire

public enum ActivityHistoryPolicy {
    public static let defaultWindowDays = 30
    public static let pageLimit = 100
    public static let maxPages = 20

    public static func window(endingOn today: BusinessDate) -> (from: BusinessDate, to: BusinessDate) {
        (BusinessCalendar.addingDays(-(defaultWindowDays - 1), to: today), today)
    }

    public static func filtered(_ records: [ActivityRecordDTO], activityTypeId: String?) -> [ActivityRecordDTO] {
        guard let activityTypeId, !activityTypeId.isEmpty else { return records }
        return records.filter { $0.activityTypeId == activityTypeId }
    }

    public static func sorted(_ records: [ActivityRecordDTO]) -> [ActivityRecordDTO] {
        records.sorted { lhs, rhs in
            if lhs.businessDate != rhs.businessDate { return lhs.businessDate > rhs.businessDate }
            if lhs.completedAt != rhs.completedAt { return lhs.completedAt > rhs.completedAt }
            return lhs.id > rhs.id
        }
    }

    public static func displayName(for record: ActivityRecordDTO, catalog: [ActivityTypeDTO]) -> String {
        if let name = record.name?.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty {
            return name
        }
        return ActivityTypeIdentity.catalogEntry(matching: record.activityTypeId, in: catalog)?.name ?? "兴趣运动"
    }

    public static func scoreCaption(value: Int?, unit: String?, metricType: String?) -> String {
        if metricType == MetricType.completion.rawValue || (value == nil && (unit == nil || unit?.isEmpty == true)) {
            return "已完成"
        }
        guard let value else { return "已完成" }
        let resolvedUnit = ActivityMetricDisplayPolicy.resolvedUnit(payload: unit, catalog: nil, metricType: metricType) ?? ""
        return resolvedUnit.isEmpty ? "\(value)" : "\(value) \(resolvedUnit)"
    }

    public static func timeCaption(_ completedAt: String) -> String {
        GrowthDailyDetailPolicy.clockCaption(completedAt)
    }

    public static func dateCaption(_ date: BusinessDate, today: BusinessDate) -> String {
        if date == today { return "今天 \(BusinessCalendar.shortMonthDay(date))" }
        let yesterday = BusinessCalendar.addingDays(-1, to: today)
        if date == yesterday { return "昨天 \(BusinessCalendar.shortMonthDay(date))" }
        return "\(BusinessCalendar.shortMonthDay(date)) \(BusinessCalendar.weekdayLabel(date))"
    }

    public static func deleteConfirmMessage(name: String, score: String, time: String) -> String {
        "确定删除「\(name) · \(score)」吗？完成时间 \(time)。删除后会重新计算个人最佳和当天进度。"
    }
}
