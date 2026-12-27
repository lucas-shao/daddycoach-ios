import Domain
import Foundation
import Wire

public struct GrowthExtraPracticeGroup: Hashable, Sendable {
    public var activityTypeId: String
    public var name: String
    public var records: [CheckInActivityDTO]
    public var totalValue: Int

    public init(activityTypeId: String, name: String, records: [CheckInActivityDTO], totalValue: Int) {
        self.activityTypeId = activityTypeId
        self.name = name
        self.records = records
        self.totalValue = totalValue
    }

    public var count: Int { records.count }
    public var isMerged: Bool { records.count > 1 }
}

public enum GrowthDayDetailKind: String, Sendable, Hashable {
    case future
    case rest
    case unplanned
    case planned
}

public enum GrowthDailyDetailPolicy {
    public static let todayPlanTitle = "今日计划"
    public static let extraPracticeTitle = "额外加练"
    public static let extraPracticeHint = "计划外的新收获"
    public static let pendingValue = "待完成"
    public static let noPlanCopy = "这一天没有安排计划"
    public static let restDayCopy = "休息日，好好放松一下"
    public static let futureDayCopy = "这一天还没到"
    public static let incompletePrefix = "她告诉爸爸："
    public static let generateDailyCard = "生成当日汇总图"
    public static let dadNoteTitle = DadNoteTextPolicy.title

    public static func parseDate(_ raw: String) -> BusinessDate? {
        BusinessDate(iso: raw)
    }

    public static func title(for date: BusinessDate) -> String {
        "\(date.month) 月 \(date.day) 日 · \(BusinessCalendar.weekdayLabel(date))"
    }

    public static func headerTitle(date: BusinessDate, today: BusinessDate) -> String {
        GrowthCalendarPolicy.selectedDaySummaryTitle(date: date, today: today)
    }

    public static func checkInStatusLabel(_ status: String) -> String {
        switch status {
        case CheckInStatus.completed.rawValue: return "全部完成"
        case CheckInStatus.partial.rawValue: return "部分完成"
        case CheckInStatus.pending.rawValue: return "未完成"
        case CheckInStatus.explained.rawValue: return "未完成"
        case CheckInStatus.rest.rawValue: return "休息日"
        case CheckInStatus.unplanned.rawValue: return "未排期"
        default: return status
        }
    }

    public static func statusCapsule(
        date: BusinessDate,
        today: BusinessDate,
        status: String,
        completed: Int,
        planned: Int
    ) -> String? {
        if date > today { return nil }
        switch status {
        case CheckInStatus.partial.rawValue:
            return "部分完成 · \(completed)/\(planned)"
        case CheckInStatus.completed.rawValue:
            return "全部完成"
        case CheckInStatus.pending.rawValue, CheckInStatus.explained.rawValue:
            if planned > 0, completed > 0, completed < planned {
                return "部分完成 · \(completed)/\(planned)"
            }
            return "未完成"
        case CheckInStatus.rest.rawValue:
            return "休息日"
        case CheckInStatus.unplanned.rawValue:
            return "未排期"
        default:
            return checkInStatusLabel(status)
        }
    }

    public static func planProgressCaption(planned: Int?, completed: Int?) -> String {
        let plannedCount = planned ?? 0
        let completedCount = completed ?? 0
        if plannedCount == 0 { return "—" }
        return PlanItemListPolicy.progressCaption(completed: completedCount, planned: plannedCount)
    }

    public static func itemStatusCaption(_ item: CheckInDetailItemDTO) -> String {
        if item.completedLater == true { return "后来完成了" }
        if item.explained == true { return "已说明原因" }
        switch item.status {
        case PlanItemStatus.completed.rawValue: return "已完成"
        case PlanItemStatus.pending.rawValue, PlanItemStatus.candidate.rawValue: return pendingValue
        default: return item.status
        }
    }

    public static func resultCaption(_ item: CheckInDetailItemDTO) -> String? {
        guard let result = item.result, let value = result.value else { return nil }
        let unit = result.unit?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return unit.isEmpty ? "\(value)" : "\(value) \(unit)"
    }

    public static func planRowValue(_ item: CheckInDetailItemDTO) -> String {
        if item.status == PlanItemStatus.completed.rawValue {
            return resultCaption(item) ?? "已完成"
        }
        return pendingValue
    }

    public static func clockCaption(_ iso: String?) -> String {
        guard let iso, iso.count >= 16 else { return iso ?? "" }
        let start = iso.index(iso.startIndex, offsetBy: 11)
        let end = iso.index(start, offsetBy: 5)
        return String(iso[start..<end])
    }

    public static func dateTimeCaption(_ iso: String) -> String {
        guard iso.count >= 16 else { return iso }
        let datePart = String(iso.prefix(10))
        return "\(datePart) \(clockCaption(iso))"
    }

    public static func dadNoteTitle(for date: BusinessDate, today: BusinessDate) -> String {
        _ = date
        _ = today
        return dadNoteTitle
    }

    public static func showsDadNote(_ note: DadNoteDTO?) -> Bool {
        DadNoteTextPolicy.showsOnGrowthDetail(note)
    }

    public static func incompleteSummary(items: [CheckInDetailItemDTO]) -> String? {
        let items = items.filter { $0.explained == true }
        guard !items.isEmpty else { return nil }
        let names = items.map(\.name).joined(separator: "、")
        let later = items.contains { $0.completedLater == true }
        if later {
            return "\(names) · 已说明原因，后来完成了"
        }
        return "\(names) · 已说明原因"
    }

    public static func incompleteSummary(mandatory: [CheckInDetailItemDTO], optional: [CheckInDetailItemDTO]) -> String? {
        incompleteSummary(items: PlanItemListPolicy.resolvedCheckInItems(items: nil, mandatory: mandatory, optional: optional))
    }

    public static func emptyDayMessage(status: String) -> (title: String, detail: String) {
        switch status {
        case CheckInStatus.rest.rawValue:
            return (restDayCopy, restDayCopy)
        case CheckInStatus.unplanned.rawValue:
            return (noPlanCopy, noPlanCopy)
        default:
            return ("这一天还没有记录", "完成计划后，会出现在这里")
        }
    }

    public static func dayKind(date: BusinessDate, today: BusinessDate, status: String) -> GrowthDayDetailKind {
        if date > today { return .future }
        if status == CheckInStatus.rest.rawValue { return .rest }
        if status == CheckInStatus.unplanned.rawValue { return .unplanned }
        return .planned
    }

    public static func showsSummaryButton(
        date: BusinessDate,
        today: BusinessDate,
        hasValidRecords: Bool
    ) -> Bool {
        date <= today && hasValidRecords
    }

    public static func extraPracticeGroups(
        activities: [CheckInActivityDTO],
        planItems: [CheckInDetailItemDTO],
        catalog: [ActivityTypeDTO]
    ) -> [GrowthExtraPracticeGroup] {
        let plannedIds = Set(planItems.compactMap(\.activityTypeId).filter { !$0.isEmpty })
        let plannedNames = Set(planItems.map(\.name))
        let extras = activities.filter { activity in
            if let source = activity.source, source == "extra" { return true }
            if let typeId = activity.activityTypeId, !typeId.isEmpty {
                if !plannedIds.isEmpty { return !plannedIds.contains(typeId) }
            }
            let name = activity.name ?? catalog.first(where: { $0.id == activity.activityTypeId })?.name ?? ""
            return !plannedNames.contains(name)
        }
        let grouped = Dictionary(grouping: extras.filter { !$0.id.isEmpty }) { activity in
            activity.activityTypeId ?? activity.name ?? activity.id
        }
        return grouped.keys.sorted().compactMap { key in
            let items = (grouped[key] ?? []).sorted { lhs, rhs in
                let left = lhs.completedAt ?? ""
                let right = rhs.completedAt ?? ""
                if left != right { return left < right }
                return lhs.id < rhs.id
            }
            guard !items.isEmpty else { return nil }
            let typeId = items.first?.activityTypeId ?? key
            let name = items.first?.name
                ?? catalog.first(where: { $0.id == typeId })?.name
                ?? "加练"
            let total = items.compactMap(\.value).reduce(0, +)
            return GrowthExtraPracticeGroup(
                activityTypeId: typeId,
                name: name,
                records: items,
                totalValue: total
            )
        }
    }

    public static func extraScoreParts(
        group: GrowthExtraPracticeGroup,
        unit: String?,
        metricType: String?
    ) -> (primary: String, total: String?) {
        let resolvedUnit = (unit?.isEmpty == false ? unit : nil)
            ?? ActivityRecordPolicy.unitLabel(metricType: metricType ?? "", unit: unit)
        if metricType == MetricType.completion.rawValue {
            if group.isMerged {
                return ("共 \(group.count) 次", nil)
            }
            return ("已完成", nil)
        }
        if group.isMerged {
            let values = group.records.compactMap(\.value)
            let same = Set(values).count <= 1
            if same, let value = values.first {
                let primary = resolvedUnit.isEmpty ? "\(value) × \(group.count)" : "\(value) \(resolvedUnit) × \(group.count)"
                let total = resolvedUnit.isEmpty ? "(共 \(group.totalValue))" : "(共 \(group.totalValue) \(resolvedUnit))"
                return (primary, total)
            }
            let total = resolvedUnit.isEmpty ? "共 \(group.totalValue)" : "共 \(group.totalValue) \(resolvedUnit)"
            return (total, nil)
        }
        guard let value = group.records.first?.value else { return ("已完成", nil) }
        if resolvedUnit.isEmpty { return ("\(value)", nil) }
        return ("\(value) \(resolvedUnit)", nil)
    }

    public static func activeIncompleteReason(_ reasons: [HomeIncompleteReasonDTO]) -> HomeIncompleteReasonDTO? {
        reasons.first { reason in
            reason.status == "active" && !reason.isContentDeleted
        }
    }

    public static func incompleteReasonCopy(_ reason: HomeIncompleteReasonDTO) -> String {
        "\(incompletePrefix)\(IncompleteReasonPolicy.displayReason(reason))"
    }

    public static func showsTodayPlanSection(kind: GrowthDayDetailKind) -> Bool {
        kind == .planned || kind == .unplanned
    }
}
