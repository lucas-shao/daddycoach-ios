import Domain
import Foundation
import Wire

public enum ActivityVisibilityPolicy {
    public static let learningCodes: Set<String> = ["math", "english"]

    public static func isLearningType(_ type: ActivityTypeDTO) -> Bool {
        if learningCodes.contains(type.code) { return true }
        if type.category == ActivityCategory.learning.rawValue { return true }
        if type.metricType == MetricType.learning.rawValue { return true }
        return false
    }

    public static func isLearningPlanItem(code: String, name: String? = nil) -> Bool {
        if learningCodes.contains(code) { return true }
        if let name, ["数学", "英文"].contains(name) { return true }
        return false
    }

    /// 关闭态去掉旧缓存里的学科项；开启态原样返回。
    public static func visibleTypes(
        _ types: [ActivityTypeDTO],
        learningEnabled: Bool = FeatureFlags.learningEnabled
    ) -> [ActivityTypeDTO] {
        guard !learningEnabled else { return types }
        return types.filter { !isLearningType($0) }
    }

    public static func selectablePlanTypes(
        _ types: [ActivityTypeDTO],
        learningEnabled: Bool = FeatureFlags.learningEnabled
    ) -> [ActivityTypeDTO] {
        visibleTypes(types, learningEnabled: learningEnabled).filter(\.isActive)
    }

    public static func visibleHomeItems(
        _ items: [HomePlanItemDTO],
        learningEnabled: Bool = FeatureFlags.learningEnabled
    ) -> [HomePlanItemDTO] {
        guard !learningEnabled else { return items }
        return items.filter { !isLearningPlanItem(code: $0.code, name: $0.name) }
    }

    public static func visibleWeeklyItems(
        _ items: [WeeklyPlanItemDTO],
        learningEnabled: Bool = FeatureFlags.learningEnabled
    ) -> [WeeklyPlanItemDTO] {
        let activeItems = items.filter {
            PlanItemListPolicy.normalizedStatus($0.status) != PlanItemStatus.removed.rawValue
        }
        guard !learningEnabled else { return activeItems }
        return activeItems.filter { !isLearningPlanItem(code: $0.code, name: $0.name) }
    }

    public static func visibleCheckInItems(
        _ items: [CheckInDetailItemDTO],
        catalog: [ActivityTypeDTO],
        learningEnabled: Bool = FeatureFlags.learningEnabled
    ) -> [CheckInDetailItemDTO] {
        guard !learningEnabled else { return items }
        return items.filter { item in
            if let type = catalog.first(where: { $0.name == item.name }) {
                return !isLearningType(type)
            }
            return !isLearningPlanItem(code: "", name: item.name)
        }
    }

    public static func visibleRecords(
        _ records: [ActivityRecordDTO],
        catalog: [ActivityTypeDTO],
        learningEnabled: Bool = FeatureFlags.learningEnabled
    ) -> [ActivityRecordDTO] {
        guard !learningEnabled else { return records }
        let hiddenIds = Set(catalog.filter(isLearningType).map(\.id))
        return records.filter { record in
            if hiddenIds.contains(record.activityTypeId) { return false }
            if let name = record.name, isLearningPlanItem(code: "", name: name) { return false }
            return true
        }
    }
}

public enum RecordPresentationPolicy {
    public static let emptyTodayCopy = "今天还没记录，挑一项开始吧"
    public static let showsTodayRecordsOnPicker = false
    public static let emptyMetricCopy = "暂无"
    public static let footerCompletedAtCopy = "今天"
    public static let historyEntryTitle = "兴趣运动（近 30 天）"
    public static let reselectAfterInvalidPlan = "有项目已经不能用了，请重新选择后再保存"

    public static func pickerSubtitle(code: String, metricType: String, unit: String?) -> String {
        if code == ActivityCode.rope.rawValue { return "记连续跳了多少个" }
        if code == ActivityCode.juggling.rawValue { return "记连续颠了多少个" }
        if code == ActivityCode.englishDaily.rawValue { return "记今天学了多少分钟" }
        if code == ActivityCode.reading.rawValue { return "记今天读了多少分钟" }
        switch metricType {
        case MetricType.count.rawValue:
            return unit == "次" ? "记连续做了多少次" : "记连续做了多少个"
        case MetricType.completion.rawValue:
            return "完成后点一下确认"
        default:
            return "记练习了多少分钟"
        }
    }

    public static func scoreText(value: Int?, unit: String?, metricType: String?) -> String {
        if metricType == MetricType.completion.rawValue || (value == nil && (unit == nil || unit?.isEmpty == true)) {
            return "已完成"
        }
        guard let value else { return "已完成" }
        let resolved = unit?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return resolved.isEmpty ? "\(value)" : "\(value) \(resolved)"
    }

    public static func todayRecordLine(
        name: String,
        value: Int?,
        unit: String?,
        metricType: String?
    ) -> String {
        "\(name) \(scoreText(value: value, unit: unit, metricType: metricType))"
    }

    public static func monthDayCaption(_ completedAt: String) -> String {
        guard completedAt.count >= 10 else { return completedAt }
        let monthDay = String(completedAt.dropFirst(5).prefix(5))
        return monthDay
    }

    public static func lastRecordCaption(
        record: ActivityRecordDTO?,
        metricType: String?
    ) -> String {
        guard let record else { return emptyMetricCopy }
        let score = scoreText(value: record.value, unit: record.unit, metricType: metricType)
        return "\(score) · \(monthDayCaption(record.completedAt))"
    }

    public static func personalBestCaption(
        best: PersonalBestItemDTO?,
        pbEnabled: Bool
    ) -> String? {
        guard pbEnabled else { return nil }
        guard let value = best?.bestValue else { return emptyMetricCopy }
        let unit = best?.unit?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return unit.isEmpty ? "\(value)" : "\(value) \(unit)"
    }

    public static func latestRecord(
        _ records: [ActivityRecordDTO],
        activityTypeId: String
    ) -> ActivityRecordDTO? {
        records
            .filter { $0.activityTypeId == activityTypeId }
            .sorted { lhs, rhs in
                if lhs.completedAt != rhs.completedAt { return lhs.completedAt > rhs.completedAt }
                return lhs.id > rhs.id
            }
            .first
    }

    public static func matchingPersonalBest(
        _ items: [PersonalBestItemDTO],
        activityTypeId: String
    ) -> PersonalBestItemDTO? {
        items.first { $0.activityTypeId == activityTypeId }
    }

    public static func deduplicated(_ records: [ActivityRecordDTO]) -> [ActivityRecordDTO] {
        var seen = Set<String>()
        var result: [ActivityRecordDTO] = []
        for record in records {
            if seen.insert(record.id).inserted {
                result.append(record)
            }
        }
        return result
    }

    public static func upserting(_ records: [ActivityRecordDTO], record: ActivityRecordDTO) -> [ActivityRecordDTO] {
        var next = records.filter { $0.id != record.id }
        next.append(record)
        return ActivityHistoryPolicy.sorted(deduplicated(next))
    }

    public static func successToast(
        name: String,
        value: Int?,
        unit: String?,
        metricType: String?
    ) -> String {
        if metricType == MetricType.completion.rawValue || value == nil {
            return "已记好啦！\(name)"
        }
        let resolved = unit?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if resolved.isEmpty {
            return "已记好啦！\(name) \(value!)"
        }
        return "已记好啦！\(name) \(value!)\(resolved)"
    }

    public static func shouldShowSuccessToast(pbOutcome: String?) -> Bool {
        !ActivityRecordPolicy.shouldCelebrate(pbOutcome: pbOutcome)
    }

    public static func shouldCelebrate(pbOutcome: String?) -> Bool {
        ActivityRecordPolicy.shouldCelebrate(pbOutcome: pbOutcome)
    }
}

public enum MutePlaybackPolicy {
    public static let accessibilityIdentifier = "settings.mute.toggle"

    public static func persistedValue(stored: Bool?) -> Bool {
        stored ?? false
    }

    public static func allowsAutoPlay(isMuted: Bool) -> Bool {
        !isMuted
    }

    public static func allowsManualPlay(isMuted: Bool) -> Bool {
        true
    }

    public static func toggled(_ current: Bool) -> Bool {
        !current
    }
}

public enum WeeklyPlanSubmitPolicy {
    public static func isUnprocessable(_ error: Error) -> Bool {
        guard let apiError = error as? APIError else { return false }
        if case .http(let status, _, _, _, _) = apiError {
            return status == 422
        }
        return false
    }
}
