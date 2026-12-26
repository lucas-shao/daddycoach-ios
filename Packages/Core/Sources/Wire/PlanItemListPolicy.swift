import Domain
import Foundation

/// 今日计划扁平列表：优先 `items`，旧缓存回退 mandatory + optional。
public enum PlanItemListPolicy {
    public static let progressCaptionPrefix = "已完成"

    public static func normalizedStatus(_ status: String) -> String {
        status == PlanItemStatus.candidate.rawValue ? PlanItemStatus.pending.rawValue : status
    }

    public static func resolvedHomeItems(
        items: [HomePlanItemDTO]?,
        mandatory: [HomePlanItemDTO],
        optional: [HomePlanItemDTO]
    ) -> [HomePlanItemDTO] {
        let source: [HomePlanItemDTO]
        if let items {
            source = items
        } else {
            source = mandatory + optional
        }
        return deduplicatedHomeItems(source).map(normalizedHomeItem)
    }

    public static func resolvedCheckInItems(
        items: [CheckInDetailItemDTO]?,
        mandatory: [CheckInDetailItemDTO],
        optional: [CheckInDetailItemDTO]
    ) -> [CheckInDetailItemDTO] {
        let source: [CheckInDetailItemDTO]
        if let items {
            source = items
        } else {
            source = mandatory + optional
        }
        return deduplicatedCheckInItems(source).map(normalizedCheckInItem)
    }

    public static func progressCaption(completed: Int, planned: Int) -> String {
        "\(progressCaptionPrefix) \(completed)/\(planned) 项"
    }

    public static func completedCount(statuses: [String]) -> Int {
        statuses.filter { normalizedStatus($0) == PlanItemStatus.completed.rawValue }.count
    }

    private static func deduplicatedHomeItems(_ items: [HomePlanItemDTO]) -> [HomePlanItemDTO] {
        var seen = Set<String>()
        var result: [HomePlanItemDTO] = []
        for item in items where seen.insert(item.planItemId).inserted {
            result.append(item)
        }
        return result
    }

    private static func deduplicatedCheckInItems(_ items: [CheckInDetailItemDTO]) -> [CheckInDetailItemDTO] {
        var seen = Set<String>()
        var result: [CheckInDetailItemDTO] = []
        for item in items where seen.insert(item.planItemId).inserted {
            result.append(item)
        }
        return result
    }

    private static func normalizedHomeItem(_ item: HomePlanItemDTO) -> HomePlanItemDTO {
        var next = item
        next.status = normalizedStatus(item.status)
        return next
    }

    private static func normalizedCheckInItem(_ item: CheckInDetailItemDTO) -> CheckInDetailItemDTO {
        var next = item
        next.status = normalizedStatus(item.status)
        return next
    }
}
