import Domain
import Foundation
import Wire

public enum GrowthDailyDetailPolicy {
    public static func parseDate(_ raw: String) -> BusinessDate? {
        BusinessDate(iso: raw)
    }

    public static func title(for date: BusinessDate) -> String {
        "\(date.month) 月 \(date.day) 日 · \(BusinessCalendar.weekdayLabel(date))"
    }

    public static func checkInStatusLabel(_ status: String) -> String {
        switch status {
        case CheckInStatus.completed.rawValue: return "已打卡"
        case CheckInStatus.partial.rawValue: return "部分完成"
        case CheckInStatus.pending.rawValue: return "未完成"
        case CheckInStatus.explained.rawValue: return "已说明原因"
        case CheckInStatus.rest.rawValue: return "休息日"
        case CheckInStatus.unplanned.rawValue: return "还没有安排"
        default: return status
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
        case PlanItemStatus.pending.rawValue, PlanItemStatus.candidate.rawValue: return "待完成"
        default: return item.status
        }
    }

    public static func resultCaption(_ item: CheckInDetailItemDTO) -> String? {
        guard let result = item.result, let value = result.value else { return nil }
        let unit = result.unit?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return unit.isEmpty ? "\(value)" : "\(value) \(unit)"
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
        if date == today { return "爸爸看完昨天总结想对你说" }
        return "这一天的爸爸留言"
    }

    public static func showsDadNote(_ note: DadNoteDTO?) -> Bool {
        guard let note else { return false }
        let text = note.content?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return !text.isEmpty || note.hasAudio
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
            return ("休息日", "这一天没有安排计划，好好休息就好")
        case CheckInStatus.unplanned.rawValue:
            return ("还没有安排", "这一天还没有保存计划")
        default:
            return ("这一天还没有记录", "完成计划或兴趣运动后，会出现在这里")
        }
    }
}
