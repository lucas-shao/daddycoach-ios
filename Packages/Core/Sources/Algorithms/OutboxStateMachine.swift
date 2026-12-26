import Domain
import Foundation

public enum OutboxState: String, Codable, Sendable, Hashable {
    case draft
    case queued
    case sending
    case acknowledged
    case unknown
    case backoff
    case waitingJob
    case needsReview
    case cancelled
    case expired
}

public struct OutboxItem: Hashable, Sendable, Codable {
    public var id: String
    public var generation: Int
    public var sequence: Int
    public var method: String
    public var path: String
    public var payloadJSON: Data?
    public var mediaRelativePath: String?
    public var idempotencyKey: String
    public var dependsOn: String?
    public var originalTime: Date
    public var attemptCount: Int
    public var nextRetryAt: Date?
    public var state: OutboxState
    public var jobId: String?
    public var lastErrorCode: String?
    public var uploadedMediaId: String?

    public init(
        id: String = UUID().uuidString,
        generation: Int,
        sequence: Int,
        method: String,
        path: String,
        payloadJSON: Data? = nil,
        mediaRelativePath: String? = nil,
        idempotencyKey: String = UUID().uuidString,
        dependsOn: String? = nil,
        originalTime: Date,
        attemptCount: Int = 0,
        nextRetryAt: Date? = nil,
        state: OutboxState = .queued,
        jobId: String? = nil,
        lastErrorCode: String? = nil,
        uploadedMediaId: String? = nil
    ) {
        self.id = id
        self.generation = generation
        self.sequence = sequence
        self.method = method
        self.path = path
        self.payloadJSON = payloadJSON
        self.mediaRelativePath = mediaRelativePath
        self.idempotencyKey = idempotencyKey
        self.dependsOn = dependsOn
        self.originalTime = originalTime
        self.attemptCount = attemptCount
        self.nextRetryAt = nextRetryAt
        self.state = state
        self.jobId = jobId
        self.lastErrorCode = lastErrorCode
        self.uploadedMediaId = uploadedMediaId
    }

    /// 传输重试复用原幂等键；内容变化必须换新键。
    public func retryKeepingKey() -> OutboxItem {
        var copy = self
        copy.attemptCount += 1
        copy.state = .sending
        return copy
    }

    public func replacingPayload(_ payload: Data, newKey: String = UUID().uuidString) -> OutboxItem {
        var copy = self
        copy.payloadJSON = payload
        copy.idempotencyKey = newKey
        copy.attemptCount = 0
        copy.state = .queued
        copy.lastErrorCode = nil
        return copy
    }
}

public enum OutboxEvent: Sendable {
    case submit
    case beginSend
    case httpSuccess
    case accepted(jobId: String)
    case jobSucceeded
    case networkFailure
    case timeoutOrCrash
    case retryableHTTP
    case conflictOrValidation(code: String)
    case cancel
    case expire
    case mediaUploaded(mediaId: String)
    case reviewResolvedNewKey(String)
    case authenticationRequired
}

public enum BackoffPolicy {
    public static let maxDelay: TimeInterval = 60
    public static let maxAutomaticAttempts = 5

    /// 1, 2, 4, ... 最多 60 秒，再加 [0, jitter] 抖动。
    public static func delay(attempt: Int, jitter: TimeInterval, retryAfter: TimeInterval? = nil) -> TimeInterval {
        if let retryAfter { return max(0, retryAfter) }
        let exp = min(maxDelay, pow(2.0, Double(max(0, attempt - 1))))
        return min(maxDelay, exp + max(0, jitter))
    }
}

public enum OutboxStateMachine {
    public static func reduce(
        item: OutboxItem,
        event: OutboxEvent,
        now: Date,
        jitter: TimeInterval = 0,
        retryAfter: TimeInterval? = nil
    ) -> OutboxItem {
        var next = item
        switch (item.state, event) {
        case (.draft, .submit):
            next.state = .queued
        case (.queued, .beginSend), (.backoff, .beginSend), (.unknown, .beginSend):
            next.state = .sending
        case (.sending, .httpSuccess), (.waitingJob, .jobSucceeded):
            next.state = .acknowledged
        case (.sending, .accepted(let jobId)):
            next.state = .waitingJob
            next.jobId = jobId
        case (.sending, .mediaUploaded(let mediaId)):
            next.uploadedMediaId = mediaId
            next.state = .queued
        case (.sending, .networkFailure), (.sending, .retryableHTTP), (.unknown, .networkFailure):
            next.attemptCount += 1
            if next.attemptCount >= BackoffPolicy.maxAutomaticAttempts {
                next.state = .needsReview
            } else {
                next.state = .backoff
                let delay = BackoffPolicy.delay(attempt: next.attemptCount, jitter: jitter, retryAfter: retryAfter)
                next.nextRetryAt = now.addingTimeInterval(delay)
            }
        case (.sending, .timeoutOrCrash):
            next.state = .unknown
        case (.sending, .conflictOrValidation(let code)), (.unknown, .conflictOrValidation(let code)):
            next.state = .needsReview
            next.lastErrorCode = code
        case (_, .cancel):
            if item.state != .acknowledged {
                next.state = .cancelled
            }
        case (_, .expire):
            if item.state != .acknowledged {
                next.state = .expired
            }
        case (.needsReview, .reviewResolvedNewKey(let key)):
            next.idempotencyKey = key
            next.state = .queued
            next.attemptCount = 0
            next.lastErrorCode = nil
        case (.sending, .authenticationRequired), (.unknown, .authenticationRequired), (.needsReview, .authenticationRequired):
            next.state = .queued
            next.nextRetryAt = nil
            next.lastErrorCode = "UNAUTHENTICATED"
        default:
            break
        }
        return next
    }

    public static func isReadyToSend(_ item: OutboxItem, now: Date) -> Bool {
        switch item.state {
        case .queued, .unknown:
            return true
        case .backoff:
            guard let next = item.nextRetryAt else { return true }
            return now >= next
        default:
            return false
        }
    }

    /// 同一幂等键重试必须保持原键。
    public static func keyForRetry(_ item: OutboxItem) -> String {
        item.idempotencyKey
    }
}

public struct MediaUploadPipeline: Sendable {
    public enum Stage: String, Sendable {
        case pendingUpload
        case uploaded
        case bound
    }

    public var stage: Stage
    public var mediaId: String?
    public var uploadKey: String
    public var businessKey: String

    public init(uploadKey: String = UUID().uuidString, businessKey: String = UUID().uuidString) {
        self.stage = .pendingUpload
        self.mediaId = nil
        self.uploadKey = uploadKey
        self.businessKey = businessKey
    }

    public mutating func markUploaded(mediaId: String) {
        self.mediaId = mediaId
        self.stage = .uploaded
    }

    public mutating func markBound() {
        guard mediaId != nil else { return }
        stage = .bound
    }

    public var canBindBusiness: Bool {
        stage == .uploaded && mediaId != nil
    }
}
