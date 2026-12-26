import Domain
import Foundation
import Wire

public struct WeeklyPlanDraftItem: Equatable, Sendable, Hashable {
    public var activityTypeId: String
    public var name: String
    public var requirementType: String
    public var locked: Bool
    public var status: String

    public init(
        activityTypeId: String,
        name: String,
        requirementType: String = RequirementType.mandatory.rawValue,
        locked: Bool = false,
        status: String = PlanItemStatus.pending.rawValue
    ) {
        self.activityTypeId = activityTypeId
        self.name = name
        self.requirementType = requirementType
        self.locked = locked
        self.status = status
    }

    public var id: String { activityTypeId }

    public var isProtected: Bool {
        locked || status == PlanItemStatus.completed.rawValue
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

    public static func draftItems(from day: WeeklyPlanDayDTO) -> [WeeklyPlanDraftItem] {
        ActivityVisibilityPolicy.visibleWeeklyItems(day.items).map {
            WeeklyPlanDraftItem(
                activityTypeId: $0.activityTypeId,
                name: $0.name,
                requirementType: RequirementType.mandatory.rawValue,
                locked: $0.locked,
                status: PlanItemListPolicy.normalizedStatus($0.status)
            )
        }
    }

    public static func canRemove(_ item: WeeklyPlanDraftItem, dayEditable: Bool) -> Bool {
        dayEditable && !item.isProtected
    }

    /// 复制按预览顺序填可编辑日，保留目标锁项、去重，跳过失效项。
    public static func applyingCopyPreview(
        preview: CopyPreviewDTO,
        days: [WeeklyPlanDayDTO],
        currentDraft: [BusinessDate: [WeeklyPlanDraftItem]],
        catalog: [ActivityTypeDTO]
    ) -> (draft: [BusinessDate: [WeeklyPlanDraftItem]], skippedInactive: Bool) {
        var next = currentDraft
        var skipped = preview.skippedInactiveCount > 0
        let daysByDate = Dictionary(uniqueKeysWithValues: days.map { ($0.businessDate, $0) })
        for previewDay in preview.days {
            let day = daysByDate[previewDay.businessDate]
            if day?.editable == false {
                continue
            }
            var copied: [WeeklyPlanDraftItem] = []
            var seen = Set<String>()
            let locked = (currentDraft[previewDay.businessDate] ?? []).filter(\.isProtected)
            for item in locked where seen.insert(item.activityTypeId).inserted {
                copied.append(item)
            }
            for item in previewDay.items {
                guard let type = catalog.first(where: { $0.id == item.activityTypeId && $0.isActive }) else {
                    skipped = true
                    continue
                }
                guard seen.insert(type.id).inserted else { continue }
                copied.append(
                    WeeklyPlanDraftItem(
                        activityTypeId: type.id,
                        name: type.name,
                        requirementType: RequirementType.mandatory.rawValue
                    )
                )
            }
            next[previewDay.businessDate] = copied
        }
        return (next, skipped)
    }

    public static func saveDays(
        dates: [BusinessDate],
        draft: [BusinessDate: [WeeklyPlanDraftItem]]
    ) -> [PutWeeklyPlanDay] {
        dates.map { day in
            PutWeeklyPlanDay(
                businessDate: day,
                items: (draft[day] ?? []).map {
                    PutWeeklyPlanItem(
                        activityTypeId: $0.activityTypeId,
                        requirementType: RequirementType.mandatory.rawValue
                    )
                }
            )
        }
    }
}
