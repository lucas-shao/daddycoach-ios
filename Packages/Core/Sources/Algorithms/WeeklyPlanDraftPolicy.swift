import Domain
import Foundation
import Wire

public struct WeeklyPlanDraftItem: Equatable, Sendable, Hashable {
    public var activityTypeId: String
    public var name: String
    public var requirementType: String

    public init(activityTypeId: String, name: String, requirementType: String) {
        self.activityTypeId = activityTypeId
        self.name = name
        self.requirementType = requirementType
    }
}

/// 空白周本地草稿预填。只改编辑草稿，不写库；复制上周不走这条路径。
public enum WeeklyPlanDraftPolicy {
    public static let blankWeekMustCodes = [
        ActivityCode.englishDaily.rawValue,
        ActivityCode.reading.rawValue
    ]

    public static func isBlankWeek(_ days: [WeeklyPlanDayDTO]) -> Bool {
        !days.isEmpty && days.allSatisfy { day in
            ActivityVisibilityPolicy.visibleWeeklyItems(day.items).isEmpty
        }
    }

    /// 只使用目录里真实可提交的预设 ULID。缺 ID、停用或同名冲突时跳过该项。
    public static func defaultMustItems(catalog: [ActivityTypeDTO]) -> [WeeklyPlanDraftItem] {
        blankWeekMustCodes.compactMap { code in
            guard let type = catalog.first(where: { $0.code == code && $0.isPreset && $0.isActive }) else {
                return nil
            }
            guard !ActivityVisibilityPolicy.isLearningType(type) else { return nil }
            guard let serverId = ActivityTypeIdentity.resolvedServerId(
                raw: type.id.isEmpty ? type.code : type.id,
                catalog: catalog
            ) else {
                return nil
            }
            return WeeklyPlanDraftItem(
                activityTypeId: serverId,
                name: type.name,
                requirementType: RequirementType.mandatory.rawValue
            )
        }
    }

    public static func applyingBlankWeekPrefill(
        days: [WeeklyPlanDayDTO],
        draft: [BusinessDate: [WeeklyPlanDraftItem]],
        catalog: [ActivityTypeDTO],
        alreadyApplied: Bool
    ) -> (draft: [BusinessDate: [WeeklyPlanDraftItem]], applied: Bool) {
        if alreadyApplied {
            return (draft, true)
        }
        guard isBlankWeek(days) else {
            return (draft, true)
        }
        let mustItems = defaultMustItems(catalog: catalog)
        guard !mustItems.isEmpty else {
            return (draft, false)
        }
        var next = draft
        var inserted = false
        for day in days {
            guard day.editable else { continue }
            if !(next[day.businessDate] ?? []).isEmpty { continue }
            next[day.businessDate] = mustItems
            inserted = true
        }
        return (next, inserted)
    }
}
