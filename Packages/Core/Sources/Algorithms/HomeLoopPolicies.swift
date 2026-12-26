import Domain
import Foundation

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
