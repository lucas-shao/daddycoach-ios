import Domain
import Foundation
import Wire

public enum ActivityRecordPolicy {
    public static let minutesHardLimit = 1440
    public static let countHardLimit = 99999
    public static let minutesSoftLimit = 120
    public static let ropeSoftLimit = 1000
    public static let jugglingSoftLimit = 500

    public static func unitLabel(metricType: String, unit: String?) -> String {
        if let unit, !unit.isEmpty { return unit }
        switch metricType {
        case MetricType.minutes.rawValue: return "分钟"
        case MetricType.count.rawValue: return "个"
        default: return ""
        }
    }

    public static func validate(metricType: String, value: Int?) -> String? {
        if metricType == MetricType.completion.rawValue { return nil }
        guard let value else { return "先写下这次的成绩吧" }
        if value <= 0 { return "成绩要大于 0" }
        if metricType == MetricType.minutes.rawValue && value > minutesHardLimit {
            return "一次最多记 1440 分钟"
        }
        if metricType == MetricType.count.rawValue && value > countHardLimit {
            return "一次最多记 99999"
        }
        return nil
    }

    public static func shouldCelebrate(pbOutcome: String?) -> Bool {
        pbOutcome == PBOutcome.breakthrough.rawValue
    }

    public static func isSoftOutlier(metricType: String, code: String, value: Int, softLimit: Int?) -> Bool {
        if let softLimit { return value > softLimit }
        if metricType == MetricType.minutes.rawValue { return value > minutesSoftLimit }
        if code == ActivityCode.rope.rawValue { return value > ropeSoftLimit }
        if code == ActivityCode.juggling.rawValue { return value > jugglingSoftLimit }
        return false
    }
}

public struct IncompletePlanItemState: Hashable, Sendable {
    public var planItemId: String
    public var name: String
    public var status: String
    public var explained: Bool

    public init(planItemId: String, name: String, status: String, explained: Bool) {
        self.planItemId = planItemId
        self.name = name
        self.status = status
        self.explained = explained
    }
}

public enum IncompleteReasonPolicy {
    public static let maxDurationSec: Double = 30
    public static let nothingToExplainCopy = "今天没有需要说明的计划项"

    /// 尚未完成、且还没有说明原因的正式计划项。
    public static func remainingItems(_ items: [IncompletePlanItemState]) -> [IncompletePlanItemState] {
        items.filter { $0.status != PlanItemStatus.completed.rawValue && !$0.explained }
    }

    public static func remainingCount(
        mandatory: [IncompletePlanItemState],
        optional: [IncompletePlanItemState]
    ) -> Int {
        remainingItems(mandatory + optional).count
    }

    /// 首页是否展示「今天完不成？语音告诉爸爸」。
    /// 休息日或未排期且没有未完成项、当日计划已全部完成、或剩余项均已说明时不展示。
    public static func shouldShowHomeEntry(
        planState: String?,
        mandatory: [IncompletePlanItemState],
        optional: [IncompletePlanItemState]
    ) -> Bool {
        if planState == PlanState.rest.rawValue { return false }
        return remainingCount(mandatory: mandatory, optional: optional) > 0
    }

    public static func canSubmitExplanation(
        remainingCount: Int,
        isUpdatingExisting: Bool
    ) -> Bool {
        remainingCount > 0 || isUpdatingExisting
    }

    public static func canSubmit(voiceMediaId: String?, localVoicePath: String?, reasonTag: String?, transcript: String?) -> Bool {
        let hasVoice = !(voiceMediaId ?? "").isEmpty || !(localVoicePath ?? "").isEmpty
        let hasTag = !(reasonTag ?? "").isEmpty
        let hasText = !(transcript ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        return hasVoice || hasTag || hasText
    }

    public static func durationAllowed(_ seconds: Double) -> Bool {
        seconds > 0 && seconds <= maxDurationSec + 0.25
    }

    public static func successCopy(serverMessage: String?) -> String {
        ProductCopy.resolvedSuccessMessage(serverMessage)
    }

    public static let maxTranscriptLength = 60
    public static let entryCopy = "今天没来得及完成？写句原因告诉爸爸"
    public static let writeActionCopy = "写一句 ›"
    public static let panelTitle = "告诉爸爸今天的情况"
    public static let deletedContentCopy = "内容已删除"
    public static let replaceVoiceHint = "保存后会替换原来的语音"
    public static let saveFailedCopy = "没保存成功，再试一次吧"
    public static let createFailedCopy = "说明还没发出去，草稿还在"
    public static let quickOptions = ["今天下课晚了", "今天作业多", "今天去同学家玩了", "今天太累了", "今天有其他安排"]

    public static func clippedTranscript(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.count <= maxTranscriptLength { return trimmed }
        return String(trimmed.prefix(maxTranscriptLength))
    }

    public static func transcriptExceedsLimit(_ raw: String) -> Bool {
        raw.trimmingCharacters(in: .whitespacesAndNewlines).count > maxTranscriptLength
    }

    public static func tagLabel(_ raw: String?) -> String? {
        guard let raw, let tag = ReasonTag(rawValue: raw) else { return nil }
        return tag.label
    }

    public static func mappedTag(forQuickOption option: String) -> ReasonTag? {
        switch option {
        case "今天下课晚了": return .lateClass
        case "今天作业多": return .lotsOfHomework
        case "今天太累了": return .tired
        default: return nil
        }
    }

    public static func displayReason(_ reason: HomeIncompleteReasonDTO) -> String {
        let sanitized = reason.sanitizedForDisplay
        if sanitized.isContentDeleted { return deletedContentCopy }
        if let text = sanitized.transcript?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty {
            return text
        }
        if let label = tagLabel(sanitized.reasonTag) { return label }
        if sanitized.hasVoice == true {
            if let seconds = sanitized.durationSec, seconds > 0 {
                return "语音 \(Int(seconds.rounded())) 秒"
            }
            return "语音说明"
        }
        return "已说明原因"
    }

    public static func submittedBannerCopy(_ reason: HomeIncompleteReasonDTO) -> String {
        "已告诉爸爸：\(displayReason(reason))"
    }

    public static func shouldShowExplainedCard(
        planState: String?,
        items: [IncompletePlanItemState],
        reasons: [HomeIncompleteReasonDTO]
    ) -> Bool {
        if planState == PlanState.rest.rawValue || planState == PlanState.unplanned.rawValue { return false }
        let unfinished = items.filter { $0.status != PlanItemStatus.completed.rawValue }
        guard !unfinished.isEmpty else { return false }
        let covered = applyingReasonCoverage(items: items, reasons: reasons)
        return reasons.contains { $0.status == "active" }
            || unfinished.contains(where: \.explained)
            || covered.contains { $0.status != PlanItemStatus.completed.rawValue && $0.explained }
    }

    /// Marks unfinished items explained when an active reason covers them.
    /// `all_remaining` covers every remaining unfinished item; per-item reasons cover `targetItemIds`.
    public static func applyingReasonCoverage(
        items: [IncompletePlanItemState],
        reasons: [HomeIncompleteReasonDTO]
    ) -> [IncompletePlanItemState] {
        let active = reasons.filter { $0.status == "active" }
        let coversAllRemaining = active.contains {
            $0.targetType == IncompleteTargetType.allRemaining.rawValue
        }
        let coveredIds = Set(active.flatMap(\.targetItemIds))
        return items.map { item in
            guard item.status != PlanItemStatus.completed.rawValue else { return item }
            var next = item
            if item.explained || coversAllRemaining || coveredIds.contains(item.planItemId) {
                next.explained = true
            }
            return next
        }
    }

    public static func remainingUnexplainedItems(
        items: [IncompletePlanItemState],
        reasons: [HomeIncompleteReasonDTO]
    ) -> [IncompletePlanItemState] {
        remainingItems(applyingReasonCoverage(items: items, reasons: reasons))
    }

    public static func shouldShowHomeEntry(
        planState: String?,
        items: [IncompletePlanItemState]
    ) -> Bool {
        shouldShowHomeEntry(planState: planState, mandatory: items, optional: [])
    }

    public static func shouldShowHomeEntry(
        planState: String?,
        items: [IncompletePlanItemState],
        reasons: [HomeIncompleteReasonDTO]
    ) -> Bool {
        shouldShowHomeEntry(
            planState: planState,
            items: applyingReasonCoverage(items: items, reasons: reasons)
        )
    }

    public static func mutationKind(existingActiveId: String?) -> IncompleteReasonMutationKind {
        if let existingActiveId, !existingActiveId.isEmpty { return .patch(id: existingActiveId) }
        return .create
    }

    public static func canMutateToday(reasonDate: BusinessDate, today: BusinessDate) -> Bool {
        reasonDate == today
    }

    public static func canWithdraw(
        contentDeleted: Bool,
        reasonDate: BusinessDate,
        today: BusinessDate
    ) -> Bool {
        !contentDeleted && canMutateToday(reasonDate: reasonDate, today: today)
    }
}

public enum IncompleteReasonMutationKind: Equatable, Sendable {
    case create
    case patch(id: String)
}

public struct OptionalSwapSnapshot: Hashable, Sendable {
    public var assignmentId: String
    public var planItemId: String
    public var name: String
    public var started: Bool
    public var completed: Bool
    public var explained: Bool
    public var canSwap: Bool
    public var swapUsed: Bool
    public var swapRemaining: Int
    public var locked: Bool
    public var version: Int

    public init(
        assignmentId: String,
        planItemId: String,
        name: String,
        started: Bool,
        completed: Bool,
        explained: Bool,
        canSwap: Bool,
        swapUsed: Bool,
        swapRemaining: Int,
        locked: Bool,
        version: Int
    ) {
        self.assignmentId = assignmentId
        self.planItemId = planItemId
        self.name = name
        self.started = started
        self.completed = completed
        self.explained = explained
        self.canSwap = canSwap
        self.swapUsed = swapUsed
        self.swapRemaining = swapRemaining
        self.locked = locked
        self.version = version
    }
}

public enum OptionalSwapPolicy {
    public static func canSwap(_ snapshot: OptionalSwapSnapshot) -> Bool {
        snapshot.canSwap
            && !snapshot.swapUsed
            && snapshot.swapRemaining > 0
            && !snapshot.locked
            && !snapshot.started
            && !snapshot.completed
            && !snapshot.explained
    }

    public static func hideSwapAfterExplain(explained: Bool) -> Bool { explained }
}

public enum PlaybackCachePolicy {
    public static func isFresh(expiresAt: Date, now: Date, skew: TimeInterval = 15) -> Bool {
        expiresAt.timeIntervalSince(now) > skew
    }

    public static func parseExpiresAt(_ raw: String) -> Date? {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = formatter.date(from: raw) { return date }
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.date(from: raw)
    }
}

public enum ISO8601Stamp {
    public static func shanghaiNow(_ date: Date = Date()) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.timeZone = BusinessCalendar.timeZone
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.string(from: date)
    }
}
