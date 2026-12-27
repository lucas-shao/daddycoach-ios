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
        planRowValue(item, activities: [], catalog: [])
    }

    public static func planRowValue(
        _ item: CheckInDetailItemDTO,
        activities: [CheckInActivityDTO],
        catalog: [ActivityTypeDTO]
    ) -> String {
        if item.status == PlanItemStatus.completed.rawValue {
            if let caption = resultCaption(item) { return caption }
            let matched = planCompletionRecords(for: item, activities: activities, planItems: [item], catalog: catalog)
            if let caption = recordedValueCaption(records: matched, catalog: catalog) {
                return caption
            }
            return "已完成"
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
        let extras = activities.filter { activity in
            !isPlanCompletionRecord(activity, activities: activities, planItems: planItems, catalog: catalog)
        }
        let grouped = Dictionary(grouping: extras.filter { !$0.id.isEmpty }) { activity in
            resolvedActivityTypeId(activity, catalog: catalog) ?? activity.name ?? activity.id
        }
        return grouped.keys.sorted().compactMap { key in
            let items = (grouped[key] ?? []).sorted { lhs, rhs in
                let left = lhs.completedAt ?? ""
                let right = rhs.completedAt ?? ""
                if left != right { return left < right }
                return lhs.id < rhs.id
            }
            guard !items.isEmpty else { return nil }
            let sample = items[0]
            let typeId = resolvedActivityTypeId(sample, catalog: catalog) ?? key
            let name = resolvedActivityName(sample, catalog: catalog)
            let total = items.compactMap(\.value).reduce(0, +)
            return GrowthExtraPracticeGroup(
                activityTypeId: typeId,
                name: name,
                records: items,
                totalValue: total
            )
        }
    }

    public static func enrichActivities(
        _ activities: [CheckInActivityDTO],
        records: [ActivityRecordDTO],
        catalog: [ActivityTypeDTO]
    ) -> [CheckInActivityDTO] {
        let recordsById = Dictionary(records.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        return activities.map { activity in
            var next = activity
            if let record = recordsById[activity.id] {
                if isBlank(next.activityTypeId) { next.activityTypeId = record.activityTypeId }
                if isBlank(next.name) { next.name = record.name }
                if next.value == nil { next.value = record.value }
                if isBlank(next.unit) { next.unit = record.unit }
                if isBlank(next.metricType) { next.metricType = record.metricType }
                if isBlank(next.completedAt) { next.completedAt = record.completedAt }
                if next.businessDate == nil { next.businessDate = record.businessDate }
                if isBlank(next.source) { next.source = record.source }
                if next.isBreakthrough == nil { next.isBreakthrough = record.isBreakthrough }
                if next.version == nil { next.version = record.version }
            }
            if let type = catalogType(for: next, catalog: catalog) {
                if isBlank(next.activityTypeId) { next.activityTypeId = type.id }
                if isBlank(next.activityCode) { next.activityCode = type.code }
                if isBlank(next.name) { next.name = type.name }
                if isBlank(next.unit) { next.unit = type.unit }
                if isBlank(next.metricType) { next.metricType = type.metricType }
            }
            return next
        }
    }

    public static func catalogType(
        for activity: CheckInActivityDTO,
        catalog: [ActivityTypeDTO]
    ) -> ActivityTypeDTO? {
        catalogType(
            activityTypeId: activity.activityTypeId,
            code: activity.activityCode,
            name: activity.name,
            catalog: catalog
        )
    }

    public static func catalogType(
        activityTypeId: String?,
        code: String?,
        name: String?,
        catalog: [ActivityTypeDTO]
    ) -> ActivityTypeDTO? {
        if let id = trimmed(activityTypeId) {
            if let match = ActivityTypeIdentity.catalogEntry(matching: id, in: catalog) {
                return match
            }
        }
        if let code = trimmed(code), !ActivityTypeIdentity.isSharedCustomCode(code) {
            if let match = ActivityTypeIdentity.catalogEntry(matching: code, in: catalog) {
                return match
            }
        }
        if let name = trimmed(name) {
            return catalog.first(where: { $0.name == name })
        }
        return nil
    }

    public static func catalogType(
        for item: CheckInDetailItemDTO,
        catalog: [ActivityTypeDTO]
    ) -> ActivityTypeDTO? {
        catalogType(activityTypeId: item.activityTypeId, code: item.code, name: item.name, catalog: catalog)
    }

    public static func resolvedActivityName(
        _ activity: CheckInActivityDTO,
        catalog: [ActivityTypeDTO]
    ) -> String {
        if let name = trimmed(activity.name) { return name }
        return catalogType(for: activity, catalog: catalog)?.name ?? "加练"
    }

    public static func resolvedActivityTypeId(
        _ activity: CheckInActivityDTO,
        catalog: [ActivityTypeDTO]
    ) -> String? {
        if let type = catalogType(for: activity, catalog: catalog) {
            return type.id
        }
        return trimmed(activity.activityTypeId) ?? trimmed(activity.activityCode)
    }

    public static func isPlanCompletionRecord(
        _ activity: CheckInActivityDTO,
        activities: [CheckInActivityDTO],
        planItems: [CheckInDetailItemDTO],
        catalog: [ActivityTypeDTO]
    ) -> Bool {
        if let planItemId = trimmed(activity.planItemId),
           planItems.contains(where: { $0.planItemId == planItemId }) {
            return true
        }
        guard let item = matchingPlanItem(for: activity, planItems: planItems, catalog: catalog) else {
            return false
        }
        let source = trimmed(activity.source)?.lowercased()
        if let source, planCompletionSources.contains(source) {
            return true
        }
        let hasDedicatedPlanRecord = activities.contains { other in
            guard other.id != activity.id else { return false }
            guard matchingPlanItem(for: other, planItems: [item], catalog: catalog) != nil else { return false }
            if let planItemId = trimmed(other.planItemId), planItemId == item.planItemId { return true }
            if let otherSource = trimmed(other.source)?.lowercased(), planCompletionSources.contains(otherSource) {
                return true
            }
            return false
        }
        return !hasDedicatedPlanRecord
    }

    public static func planCompletionRecords(
        for item: CheckInDetailItemDTO,
        activities: [CheckInActivityDTO],
        planItems: [CheckInDetailItemDTO],
        catalog: [ActivityTypeDTO]
    ) -> [CheckInActivityDTO] {
        activities.filter { activity in
            matchingPlanItem(for: activity, planItems: [item], catalog: catalog) != nil
                && isPlanCompletionRecord(activity, activities: activities, planItems: planItems, catalog: catalog)
        }
        .sorted { lhs, rhs in
            let left = lhs.completedAt ?? ""
            let right = rhs.completedAt ?? ""
            if left != right { return left < right }
            return lhs.id < rhs.id
        }
    }

    private static let planCompletionSources: Set<String> = ["plan", "optional", "mandatory"]

    private static func matchingPlanItem(
        for activity: CheckInActivityDTO,
        planItems: [CheckInDetailItemDTO],
        catalog: [ActivityTypeDTO]
    ) -> CheckInDetailItemDTO? {
        if let planItemId = trimmed(activity.planItemId),
           let item = planItems.first(where: { $0.planItemId == planItemId }) {
            return item
        }
        let activityType = catalogType(for: activity, catalog: catalog)
        let activityTypeId = resolvedActivityTypeId(activity, catalog: catalog)
        let activityName = trimmed(activity.name) ?? activityType?.name
        return planItems.first { item in
            if let itemTypeId = trimmed(item.activityTypeId), let activityTypeId, itemTypeId == activityTypeId {
                return true
            }
            if let itemType = catalogType(for: item, catalog: catalog), let activityType, itemType.id == activityType.id {
                return true
            }
            if let itemCode = trimmed(item.code),
               !ActivityTypeIdentity.isSharedCustomCode(itemCode),
               let activityCode = trimmed(activity.activityCode) ?? activityType?.code,
               itemCode == activityCode {
                return true
            }
            if let activityName, activityName == item.name {
                return true
            }
            return false
        }
    }

    private static func recordedValueCaption(
        records: [CheckInActivityDTO],
        catalog: [ActivityTypeDTO]
    ) -> String? {
        guard !records.isEmpty else { return nil }
        let type = records.first.flatMap { catalogType(for: $0, catalog: catalog) }
        let group = GrowthExtraPracticeGroup(
            activityTypeId: records.first.flatMap { resolvedActivityTypeId($0, catalog: catalog) } ?? "",
            name: records.first.map { resolvedActivityName($0, catalog: catalog) } ?? "",
            records: records,
            totalValue: records.compactMap(\.value).reduce(0, +)
        )
        let display = ActivityMetricDisplayPolicy.resolvedDisplay(
            payloadUnit: records.first?.unit,
            payloadMetricType: records.first?.metricType,
            catalogUnit: type?.unit,
            catalogMetricType: type?.metricType
        )
        let parts = extraScoreParts(
            group: group,
            unit: display.unit,
            metricType: display.metricType
        )
        if parts.primary == "已完成", records.allSatisfy({ $0.value == nil }) {
            return nil
        }
        if let total = parts.total {
            return "\(parts.primary) \(total)"
        }
        return parts.primary
    }

    private static func trimmed(_ value: String?) -> String? {
        guard let value else { return nil }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    private static func isBlank(_ value: String?) -> Bool {
        trimmed(value) == nil
    }

    public static func extraScoreParts(
        group: GrowthExtraPracticeGroup,
        unit: String?,
        metricType: String?
    ) -> (primary: String, total: String?) {
        let display = ActivityMetricDisplayPolicy.resolvedDisplay(
            payloadUnit: unit ?? group.records.first?.unit,
            payloadMetricType: metricType ?? group.records.first?.metricType,
            catalogUnit: group.records.first?.unit,
            catalogMetricType: group.records.first?.metricType
        )
        let resolvedUnit = display.unit ?? ""
        let metricType = display.metricType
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
