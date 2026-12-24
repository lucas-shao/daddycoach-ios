import Domain
import Foundation
import Wire

public enum TimeAnomalyChoice: String, Sendable, Hashable {
    case keepRecordedTime
    case useServerTime
}

public enum TimeAnomalyPhase: String, Sendable, Hashable {
    case idle
    case awaitingConfirm
    case retrying
    case expired
    case completed
    case cancelled
}

public struct TimeAnomalyPrompt: Sendable, Hashable {
    public var token: String
    public var issuedAt: Date
    public var expiresAt: Date
    public var clientCompletedAt: String?
    public var serverNow: String?
    public var suggestedBusinessDate: String?
    public var reason: String?
    public var message: String
    public var activityTypeId: String
    public var value: Int?
    public var originalCompletedAt: String
    public var originalIdempotencyKey: String

    public init(
        token: String,
        issuedAt: Date,
        expiresAt: Date,
        clientCompletedAt: String?,
        serverNow: String?,
        suggestedBusinessDate: String?,
        reason: String?,
        message: String,
        activityTypeId: String,
        value: Int?,
        originalCompletedAt: String,
        originalIdempotencyKey: String
    ) {
        self.token = token
        self.issuedAt = issuedAt
        self.expiresAt = expiresAt
        self.clientCompletedAt = clientCompletedAt
        self.serverNow = serverNow
        self.suggestedBusinessDate = suggestedBusinessDate
        self.reason = reason
        self.message = message
        self.activityTypeId = activityTypeId
        self.value = value
        self.originalCompletedAt = originalCompletedAt
        self.originalIdempotencyKey = originalIdempotencyKey
    }
}

public struct TimeAnomalyState: Sendable, Hashable {
    public var phase: TimeAnomalyPhase
    public var prompt: TimeAnomalyPrompt?
    public var lastChoice: TimeAnomalyChoice?

    public static let idle = TimeAnomalyState(phase: .idle, prompt: nil, lastChoice: nil)

    public init(phase: TimeAnomalyPhase, prompt: TimeAnomalyPrompt?, lastChoice: TimeAnomalyChoice?) {
        self.phase = phase
        self.prompt = prompt
        self.lastChoice = lastChoice
    }
}

public enum TimeAnomalyEvent: Sendable, Hashable {
    case receivedConfirmRequired(TimeAnomalyPrompt)
    case choose(TimeAnomalyChoice)
    case retrySucceeded
    case retryFailedKeepPrompt
    case expireIfNeeded(now: Date)
    case cancel
}

public enum TimeAnomalyPolicy {
    public static let tokenTTL: TimeInterval = 15 * 60
    public static let defaultMessage = "这条离线记录的时间看起来不太对，请确认后再保存"
    public static let keepTitle = "保留记录时间"
    public static let serverTitle = "改用服务器时间"
    public static let expiredMessage = "确认已过期，请重新保存这条记录"

    public static func prompt(
        from payload: APIErrorPayload,
        message: String,
        activityTypeId: String,
        value: Int?,
        originalCompletedAt: String,
        originalIdempotencyKey: String,
        now: Date
    ) -> TimeAnomalyPrompt? {
        guard let token = payload.resolvedTimeAnomalyToken else { return nil }
        let display = {
            let trimmed = (payload.message ?? message).trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? defaultMessage : trimmed
        }()
        return TimeAnomalyPrompt(
            token: token,
            issuedAt: now,
            expiresAt: now.addingTimeInterval(tokenTTL),
            clientCompletedAt: payload.clientCompletedAt,
            serverNow: payload.serverNow,
            suggestedBusinessDate: payload.suggestedBusinessDate,
            reason: payload.reason,
            message: display,
            activityTypeId: activityTypeId,
            value: value,
            originalCompletedAt: originalCompletedAt,
            originalIdempotencyKey: originalIdempotencyKey
        )
    }

    public static func isExpired(_ prompt: TimeAnomalyPrompt, now: Date) -> Bool {
        now >= prompt.expiresAt
    }

    public static func reduce(state: TimeAnomalyState, event: TimeAnomalyEvent, now: Date) -> TimeAnomalyState {
        var next = state
        switch event {
        case .receivedConfirmRequired(let prompt):
            next.phase = .awaitingConfirm
            next.prompt = prompt
            next.lastChoice = nil
        case .choose(let choice):
            guard next.phase == .awaitingConfirm, let prompt = next.prompt else { return next }
            if isExpired(prompt, now: now) {
                next.phase = .expired
                return next
            }
            next.phase = .retrying
            next.lastChoice = choice
        case .retrySucceeded:
            next.phase = .completed
            next.prompt = nil
        case .retryFailedKeepPrompt:
            if let prompt = next.prompt, isExpired(prompt, now: now) {
                next.phase = .expired
            } else {
                next.phase = .awaitingConfirm
            }
        case .expireIfNeeded(let checkNow):
            if let prompt = next.prompt, isExpired(prompt, now: checkNow), next.phase == .awaitingConfirm || next.phase == .retrying {
                next.phase = .expired
            }
        case .cancel:
            next.phase = .cancelled
            next.prompt = nil
            next.lastChoice = nil
        }
        return next
    }

    /// 确认后必须换新 Idempotency-Key，并带上令牌；可选改用服务器时间。
    public static func retryRequest(
        original: CreateActivityRecordRequest,
        prompt: TimeAnomalyPrompt,
        choice: TimeAnomalyChoice,
        now: Date
    ) -> CreateActivityRecordRequest? {
        guard !isExpired(prompt, now: now) else { return nil }
        var next = original
        next.timeAnomalyConfirmToken = prompt.token
        next.useServerTime = choice == .useServerTime
        next.offline = true
        return next
    }

    public static func reasonLabel(_ raw: String?) -> String {
        switch TimeAnomalyReason(rawValue: raw ?? "") {
        case .clockFuture: return "记录时间比服务器快了一些"
        case .clockTooOld: return "记录时间看起来太早了"
        case .crossDaySkew: return "记录时间跨过了今天"
        case .none: return defaultMessage
        }
    }
}
