import Domain
import Foundation
import Wire

public enum PersonalBestPolicy {
    public static let emptyCopy = ProductCopy.firstPBEmpty
    public static let compareHint = "只和自己比"
    public static let subtitle = "只和自己比，每一次进步都值得开心"
    public static let badgeTitle = "个人最佳"
    public static let countMetricLabel = "一次最多"
    public static let durationMetricLabel = "单次最长"
    public static let allTypesFilterId = ""
    public static let cardsAreDisplayOnly = true

    public static func hasRecord(_ item: PersonalBestItemDTO) -> Bool {
        item.bestValue != nil
    }

    public static func recordedItems(_ items: [PersonalBestItemDTO], catalog: [ActivityTypeDTO]) -> [PersonalBestItemDTO] {
        quantifiableItems(items, catalog: catalog).filter(hasRecord)
    }

    public static func recordCountCaption(_ count: Int) -> String {
        "已有 \(count) 项纪录"
    }

    public static func metricLabel(metricType: String?, unit: String? = nil) -> String {
        let resolved = ActivityMetricDisplayPolicy.resolvedMetricType(
            payload: metricType,
            unit: unit,
            catalog: nil
        )
        return resolved == MetricType.minutes.rawValue ? durationMetricLabel : countMetricLabel
    }

    public static func metricLabel(for item: PersonalBestItemDTO, catalogType: ActivityTypeDTO?) -> String {
        let display = ActivityMetricDisplayPolicy.resolvedDisplay(
            payloadUnit: item.unit,
            payloadMetricType: item.metricType,
            catalogUnit: catalogType?.unit,
            catalogMetricType: catalogType?.metricType
        )
        return metricLabel(metricType: display.metricType, unit: display.unit)
    }

    public static func gridColumnCount(recordCount: Int) -> Int {
        recordCount > 4 ? 3 : 2
    }

    public static func scoreCaption(_ item: PersonalBestItemDTO) -> String {
        guard let value = item.bestValue else { return emptyCopy }
        let unit = item.unit?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return unit.isEmpty ? "\(value)" : "\(value) \(unit)"
    }

    public static func achievedCaption(_ achievedAt: String?) -> String {
        guard let achievedAt, !achievedAt.isEmpty else { return "还没有达成时间" }
        if let date = achievedDate(achievedAt) {
            return "\(date.year) 年 \(date.month) 月 \(date.day) 日 达到"
        }
        return "\(GrowthDailyDetailPolicy.dateTimeCaption(achievedAt)) 达到"
    }

    public static func achievedDate(_ achievedAt: String) -> BusinessDate? {
        if achievedAt.count >= 10, let date = BusinessDate(iso: String(achievedAt.prefix(10))) {
            return date
        }
        if let parsed = DadNoteTextPolicy.parseISO8601(achievedAt) {
            return BusinessCalendar.businessDate(from: parsed)
        }
        return nil
    }

    public static func breakthroughCountCaption(_ events: [BreakthroughEventDTO]?) -> String {
        let count = events?.count ?? 0
        if count == 0 { return "还没有突破记录" }
        return "历史突破 \(count) 次"
    }

    public static func resolvedDelta(previousValue: Int, newValue: Int, delta: Int?) -> Int {
        if let delta { return delta }
        return newValue - previousValue
    }

    public static func improvementCaption(previousValue: Int, newValue: Int, delta: Int?, unit: String?) -> String {
        let gain = resolvedDelta(previousValue: previousValue, newValue: newValue, delta: delta)
        let unitText = unit?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if gain > 0 {
            return unitText.isEmpty ? "比上次多 \(gain)" : "比上次多 \(gain) \(unitText)"
        }
        if gain == 0 { return "和上次最好成绩一样" }
        return unitText.isEmpty ? "这次记下 \(newValue)" : "这次记下 \(newValue) \(unitText)"
    }

    public static func sortedEvents(_ events: [BreakthroughEventDTO]) -> [BreakthroughEventDTO] {
        events.sorted { lhs, rhs in
            let left = lhs.achievedAt ?? ""
            let right = rhs.achievedAt ?? ""
            if left != right { return left > right }
            return (lhs.id ?? "") > (rhs.id ?? "")
        }
    }

    public static func filteredEvents(_ events: [BreakthroughEventDTO], activityTypeId: String?) -> [BreakthroughEventDTO] {
        guard let activityTypeId, !activityTypeId.isEmpty else { return events }
        return events.filter { event in
            guard let eventType = event.activityTypeId, !eventType.isEmpty else { return true }
            return eventType == activityTypeId
        }
    }

    public static func attachingType(
        _ events: [BreakthroughEventDTO],
        activityTypeId: String,
        name: String,
        unit: String?
    ) -> [BreakthroughEventDTO] {
        events.map { event in
            var copy = event
            if copy.activityTypeId == nil || copy.activityTypeId?.isEmpty == true {
                copy.activityTypeId = activityTypeId
            }
            if copy.name == nil || copy.name?.isEmpty == true {
                copy.name = name
            }
            if copy.unit == nil || copy.unit?.isEmpty == true {
                copy.unit = unit
            }
            return copy
        }
    }

    public static func quantifiableItems(_ items: [PersonalBestItemDTO], catalog: [ActivityTypeDTO]) -> [PersonalBestItemDTO] {
        items.filter { item in
            guard let type = catalog.first(where: { $0.id == item.activityTypeId }) else { return true }
            return type.pbEnabled && type.metricType != MetricType.completion.rawValue && type.metricType != MetricType.learning.rawValue
        }
    }
}
