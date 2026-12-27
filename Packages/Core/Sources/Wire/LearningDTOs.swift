import Domain
import Foundation

public struct CreateActivityRecordRequest: Codable, Sendable {
    public var activityTypeId: String
    public var value: Int?
    public var completedAt: String
    public var offline: Bool
    public var outlierConfirmToken: String?
    public var timeAnomalyConfirmToken: String?
    public var useServerTime: Bool
    public var planItemId: String?

    public init(
        activityTypeId: String,
        value: Int?,
        completedAt: String,
        offline: Bool,
        outlierConfirmToken: String?,
        planItemId: String?,
        timeAnomalyConfirmToken: String? = nil,
        useServerTime: Bool = false
    ) {
        self.activityTypeId = activityTypeId
        self.value = value
        self.completedAt = completedAt
        self.offline = offline
        self.outlierConfirmToken = outlierConfirmToken
        self.timeAnomalyConfirmToken = timeAnomalyConfirmToken
        self.useServerTime = useServerTime
        self.planItemId = planItemId
    }
}

public struct ActivityRecordDTO: Codable, Sendable, Hashable {
    public var id: String
    public var activityTypeId: String
    public var name: String?
    public var value: Int?
    public var unit: String?
    public var metricType: String?
    public var completedAt: String
    public var businessDate: BusinessDate
    public var source: String
    public var isBreakthrough: Bool
    public var version: Int

    public init(
        id: String,
        activityTypeId: String,
        name: String? = nil,
        value: Int?,
        unit: String?,
        completedAt: String,
        businessDate: BusinessDate,
        source: String,
        isBreakthrough: Bool,
        version: Int,
        metricType: String? = nil
    ) {
        self.id = id
        self.activityTypeId = activityTypeId
        self.name = name
        self.value = value
        self.unit = unit
        self.metricType = metricType
        self.completedAt = completedAt
        self.businessDate = businessDate
        self.source = source
        self.isBreakthrough = isBreakthrough
        self.version = version
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: FlexibleCodingKey.self)
        id = container.decodeFirstPresent(String.self, keys: ["id"]) ?? ""
        activityTypeId = container.decodeFirstPresent(
            String.self,
            keys: ["activityTypeId", "activity_type_id"]
        ) ?? ""
        name = container.decodeFirstPresent(String.self, keys: ["name", "activityName", "activity_name"])
        value = container.decodeFirstPresent(Int.self, keys: ["value"])
        unit = container.decodeFirstPresent(String.self, keys: ["unit"])
        metricType = container.decodeFirstPresent(String.self, keys: ["metricType", "metric_type"])
        completedAt = container.decodeFirstPresent(String.self, keys: ["completedAt", "completed_at"]) ?? ""
        if let rawDate = container.decodeFirstPresent(String.self, keys: ["businessDate", "business_date"]) {
            businessDate = BusinessDate(iso: rawDate) ?? BusinessDate(iso: "1970-01-01")!
        } else {
            businessDate = BusinessDate(iso: "1970-01-01")!
        }
        source = container.decodeFirstPresent(String.self, keys: ["source"]) ?? ""
        isBreakthrough = container.decodeFirstPresent(Bool.self, keys: ["isBreakthrough", "is_breakthrough"]) ?? false
        version = container.decodeFirstPresent(Int.self, keys: ["version"]) ?? 1
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(activityTypeId, forKey: .activityTypeId)
        try container.encodeIfPresent(name, forKey: .name)
        try container.encodeIfPresent(value, forKey: .value)
        try container.encodeIfPresent(unit, forKey: .unit)
        try container.encodeIfPresent(metricType, forKey: .metricType)
        try container.encode(completedAt, forKey: .completedAt)
        try container.encode(businessDate, forKey: .businessDate)
        try container.encode(source, forKey: .source)
        try container.encode(isBreakthrough, forKey: .isBreakthrough)
        try container.encode(version, forKey: .version)
    }

    private enum CodingKeys: String, CodingKey {
        case id, activityTypeId, name, value, unit, metricType
        case completedAt, businessDate, source, isBreakthrough, version
    }
}

public struct PatchActivityRecordRequest: Codable, Sendable {
    public var version: Int
    public var value: Int?
    public var outlierConfirmToken: String?

    public init(version: Int, value: Int?, outlierConfirmToken: String? = nil) {
        self.version = version
        self.value = value
        self.outlierConfirmToken = outlierConfirmToken
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(version, forKey: .version)
        try container.encodeIfPresent(value, forKey: .value)
        try container.encode(outlierConfirmToken, forKey: .outlierConfirmToken)
    }
}

public struct PersonalBestDTO: Codable, Sendable {
    public var bestValue: Int?
    public var unit: String?
    public var achievedAt: String?
    public var recordId: String?
}

public struct BreakthroughEventDTO: Codable, Sendable, Hashable {
    public var id: String?
    public var recordId: String?
    public var activityTypeId: String?
    public var name: String?
    public var unit: String?
    public var previousValue: Int
    public var newValue: Int
    public var delta: Int
    public var achievedAt: String?

    public init(
        id: String? = nil,
        recordId: String? = nil,
        activityTypeId: String? = nil,
        name: String? = nil,
        unit: String? = nil,
        previousValue: Int,
        newValue: Int,
        delta: Int,
        achievedAt: String? = nil
    ) {
        self.id = id
        self.recordId = recordId
        self.activityTypeId = activityTypeId
        self.name = name
        self.unit = unit
        self.previousValue = previousValue
        self.newValue = newValue
        self.delta = delta
        self.achievedAt = achievedAt
    }
}

public struct CelebrationPhotoDTO: Codable, Sendable {
    public var id: String
    public var mediaId: String

    public init(id: String, mediaId: String) {
        self.id = id
        self.mediaId = mediaId
    }
}

public struct CelebrationDTO: Codable, Sendable {
    public var eventId: String
    public var photo: CelebrationPhotoDTO?
    public var voiceClip: CelebrationPhotoDTO?
    public var alsoCheckedIn: Bool

    public init(
        eventId: String,
        photo: CelebrationPhotoDTO? = nil,
        voiceClip: CelebrationPhotoDTO? = nil,
        alsoCheckedIn: Bool = false
    ) {
        self.eventId = eventId
        self.photo = photo
        self.voiceClip = voiceClip
        self.alsoCheckedIn = alsoCheckedIn
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        eventId = try container.decode(String.self, forKey: .eventId)
        photo = try container.decodeIfPresent(CelebrationPhotoDTO.self, forKey: .photo)
        voiceClip = try container.decodeIfPresent(CelebrationPhotoDTO.self, forKey: .voiceClip)
        alsoCheckedIn = try container.decodeIfPresent(Bool.self, forKey: .alsoCheckedIn) ?? false
    }
}

public struct AffectedTaskDTO: Codable, Sendable {
    public var planItemId: String
    public var status: String
}

public struct ActivityRecordResponse: Codable, Sendable {
    public var record: ActivityRecordDTO
    public var personalBest: PersonalBestDTO?
    public var pbOutcome: String
    public var breakthroughEvent: BreakthroughEventDTO?
    public var checkIn: CheckInDTO?
    public var affectedTasks: [AffectedTaskDTO]?
    public var celebration: CelebrationDTO?
}

public struct PersonalBestItemDTO: Codable, Sendable, Hashable {
    public var activityTypeId: String
    public var name: String
    public var unit: String?
    public var metricType: String?
    public var bestValue: Int?
    public var achievedAt: String?
    public var recordId: String?
    public var recentEvents: [BreakthroughEventDTO]?

    public init(
        activityTypeId: String,
        name: String,
        unit: String?,
        bestValue: Int?,
        achievedAt: String?,
        recordId: String?,
        recentEvents: [BreakthroughEventDTO]?,
        metricType: String? = nil
    ) {
        self.activityTypeId = activityTypeId
        self.name = name
        self.unit = unit
        self.metricType = metricType
        self.bestValue = bestValue
        self.achievedAt = achievedAt
        self.recordId = recordId
        self.recentEvents = recentEvents
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: FlexibleCodingKey.self)
        activityTypeId = container.decodeFirstPresent(
            String.self,
            keys: ["activityTypeId", "activity_type_id"]
        ) ?? ""
        name = container.decodeFirstPresent(String.self, keys: ["name", "activityName", "activity_name"]) ?? ""
        unit = container.decodeFirstPresent(String.self, keys: ["unit"])
        metricType = container.decodeFirstPresent(String.self, keys: ["metricType", "metric_type"])
        bestValue = container.decodeFirstPresent(Int.self, keys: ["bestValue", "best_value"])
        achievedAt = container.decodeFirstPresent(String.self, keys: ["achievedAt", "achieved_at"])
        recordId = container.decodeFirstPresent(String.self, keys: ["recordId", "record_id"])
        recentEvents = container.decodeFirstPresent([BreakthroughEventDTO].self, keys: ["recentEvents", "recent_events"])
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(activityTypeId, forKey: .activityTypeId)
        try container.encode(name, forKey: .name)
        try container.encodeIfPresent(unit, forKey: .unit)
        try container.encodeIfPresent(metricType, forKey: .metricType)
        try container.encodeIfPresent(bestValue, forKey: .bestValue)
        try container.encodeIfPresent(achievedAt, forKey: .achievedAt)
        try container.encodeIfPresent(recordId, forKey: .recordId)
        try container.encodeIfPresent(recentEvents, forKey: .recentEvents)
    }

    private enum CodingKeys: String, CodingKey {
        case activityTypeId, name, unit, metricType, bestValue, achievedAt, recordId, recentEvents
    }
}

/// `GET /personal-bests/{typeId}/events`：契约写明「历史突破序列（最新在前）」。
/// 兼容 `{ items, nextCursor }` 分页信封，以及直接返回 `events` 数组的形态。
public struct PersonalBestEventsDTO: Codable, Sendable {
    public var items: [BreakthroughEventDTO]
    public var nextCursor: String?

    public init(items: [BreakthroughEventDTO], nextCursor: String? = nil) {
        self.items = items
        self.nextCursor = nextCursor
    }

    public init(from decoder: Decoder) throws {
        if let page = try? PageDTO<BreakthroughEventDTO>(from: decoder) {
            items = page.items
            nextCursor = page.nextCursor
            return
        }
        if var unkeyed = try? decoder.unkeyedContainer() {
            var decoded: [BreakthroughEventDTO] = []
            while !unkeyed.isAtEnd {
                decoded.append(try unkeyed.decode(BreakthroughEventDTO.self))
            }
            items = decoded
            nextCursor = nil
            return
        }
        let container = try decoder.container(keyedBy: CodingKeys.self)
        if let events = try container.decodeIfPresent([BreakthroughEventDTO].self, forKey: .events) {
            items = events
            nextCursor = try container.decodeIfPresent(String.self, forKey: .nextCursor)
            return
        }
        items = try container.decodeIfPresent([BreakthroughEventDTO].self, forKey: .items) ?? []
        nextCursor = try container.decodeIfPresent(String.self, forKey: .nextCursor)
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(items, forKey: .items)
        try container.encodeIfPresent(nextCursor, forKey: .nextCursor)
    }

    private enum CodingKeys: String, CodingKey {
        case items, events, nextCursor
    }
}

public struct CelebrationReceiptRequest: Codable, Sendable {
    public var presented: Bool
    public var played: Bool
    public var skipped: Bool

    public init(presented: Bool, played: Bool, skipped: Bool) {
        self.presented = presented
        self.played = played
        self.skipped = skipped
    }
}

public struct OptionalAssignedItemDTO: Codable, Sendable {
    public var planItemId: String
    public var activityTypeId: String
    public var name: String
    public var started: Bool
    public var completed: Bool
    public var explained: Bool

    public init(
        planItemId: String,
        activityTypeId: String,
        name: String,
        started: Bool,
        completed: Bool,
        explained: Bool
    ) {
        self.planItemId = planItemId
        self.activityTypeId = activityTypeId
        self.name = name
        self.started = started
        self.completed = completed
        self.explained = explained
    }
}

public struct DailyOptionalAssignmentDTO: Codable, Sendable {
    public var id: String
    public var businessDate: BusinessDate
    public var assignedItems: [OptionalAssignedItemDTO]
    public var swapRemaining: Int
    public var swapUsed: Bool
    public var canSwap: Bool
    public var noCandidateReason: String?
    public var locked: Bool
    public var version: Int
    public var replacementHistory: [ReplacementHistoryDTO]

    public init(
        id: String,
        businessDate: BusinessDate,
        assignedItems: [OptionalAssignedItemDTO],
        swapRemaining: Int,
        swapUsed: Bool,
        canSwap: Bool,
        noCandidateReason: String?,
        locked: Bool,
        version: Int,
        replacementHistory: [ReplacementHistoryDTO]
    ) {
        self.id = id
        self.businessDate = businessDate
        self.assignedItems = assignedItems
        self.swapRemaining = swapRemaining
        self.swapUsed = swapUsed
        self.canSwap = canSwap
        self.noCandidateReason = noCandidateReason
        self.locked = locked
        self.version = version
        self.replacementHistory = replacementHistory
    }
}

public struct AssignmentActionRequest: Codable, Sendable {
    public var planItemId: String
    public var version: Int
    public init(planItemId: String, version: Int) {
        self.planItemId = planItemId
        self.version = version
    }
}

public struct DailyChallengeItemDTO: Codable, Sendable {
    public var id: String
    public var index: Int
    public var total: Int
    public var mistakeId: String?
    public var variantId: String?
    public var knowledgeTags: [String]
    public var question: String
    public var status: String
    public var mastery: String?
    public var correctStreak: Int?
}

public struct DailyChallengeListDTO: Codable, Sendable {
    public var businessDate: BusinessDate
    public var state: String
    public var items: [DailyChallengeItemDTO]
}

public struct MistakeItemDTO: Codable, Sendable, Hashable {
    public var id: String
    public var summary: String
    public var tags: [String]
    public var difficultyPoint: String?
    public var archivedDate: BusinessDate
    public var mastery: String
    public var correctStreak: Int
    public var lastPracticeAt: String?
    public var subject: String?
    public var imageMediaId: String?

    public init(
        id: String,
        summary: String,
        tags: [String],
        difficultyPoint: String?,
        archivedDate: BusinessDate,
        mastery: String,
        correctStreak: Int,
        lastPracticeAt: String?,
        subject: String? = nil,
        imageMediaId: String? = nil
    ) {
        self.id = id
        self.summary = summary
        self.tags = tags
        self.difficultyPoint = difficultyPoint
        self.archivedDate = archivedDate
        self.mastery = mastery
        self.correctStreak = correctStreak
        self.lastPracticeAt = lastPracticeAt
        self.subject = subject
        self.imageMediaId = imageMediaId
    }
}

public struct MistakeAttemptDTO: Codable, Sendable, Hashable {
    public var id: String
    public var answer: String?
    public var verdict: String?
    public var submittedAt: String?
    public var hintUsed: Bool?
}

public struct MistakeMasteryEventDTO: Codable, Sendable, Hashable {
    public var at: String
    public var from: String?
    public var to: String
    public var correctStreak: Int?
}

public struct MistakeDetailDTO: Codable, Sendable {
    public var id: String
    public var summary: String
    public var tags: [String]
    public var difficultyPoint: String?
    public var archivedDate: BusinessDate
    public var mastery: String
    public var correctStreak: Int
    public var lastPracticeAt: String?
    public var subject: String?
    public var imageMediaId: String?
    public var unlockedSolution: MathSolutionDTO?
    public var firstAttempt: MistakeAttemptDTO?
    public var laterAttempts: [MistakeAttemptDTO]?
    public var reviewTimes: [String]?
    public var masteryHistory: [MistakeMasteryEventDTO]?
    public var tutoringNotes: [String]?
}

public struct MistakePracticeResponse: Codable, Sendable {
    public var variant: MathVariantDTO?
    public var jobId: String?
    public var ai: AIStatusDTO?
}

public struct DailyChallengeDetailDTO: Codable, Sendable {
    public var id: String
    public var index: Int
    public var total: Int
    public var mistakeId: String?
    public var variantId: String?
    public var knowledgeTags: [String]
    public var question: String
    public var status: String
    public var mastery: String?
    public var correctStreak: Int?
    public var existingAnswer: String?
    public var hintUsed: Bool?
    public var unit: String?

    public init(
        id: String,
        index: Int,
        total: Int,
        mistakeId: String?,
        variantId: String?,
        knowledgeTags: [String],
        question: String,
        status: String,
        mastery: String?,
        correctStreak: Int?,
        existingAnswer: String?,
        hintUsed: Bool?,
        unit: String?
    ) {
        self.id = id
        self.index = index
        self.total = total
        self.mistakeId = mistakeId
        self.variantId = variantId
        self.knowledgeTags = knowledgeTags
        self.question = question
        self.status = status
        self.mastery = mastery
        self.correctStreak = correctStreak
        self.existingAnswer = existingAnswer
        self.hintUsed = hintUsed
        self.unit = unit
    }
}

public struct TimeAnomalyConfirmDTO: Codable, Sendable, Hashable {
    public var confirmToken: String?
    public var timeAnomalyConfirmToken: String?
    public var clientCompletedAt: String?
    public var serverNow: String?
    public var suggestedBusinessDate: String?
    public var reason: String?
    public var message: String?

    public var resolvedToken: String? {
        let primary = timeAnomalyConfirmToken?.trimmingCharacters(in: .whitespacesAndNewlines)
        if let primary, !primary.isEmpty { return primary }
        let fallback = confirmToken?.trimmingCharacters(in: .whitespacesAndNewlines)
        if let fallback, !fallback.isEmpty { return fallback }
        return nil
    }
}

public struct RecognitionRegionMeta: Codable, Sendable {
    public var order: Int
    public var mediaId: String
    public var normalizedPath: [[Double]]?

    public init(order: Int, mediaId: String, normalizedPath: [[Double]]? = nil) {
        self.order = order
        self.mediaId = mediaId
        self.normalizedPath = normalizedPath
    }
}

public struct RecognitionMeta: Codable, Sendable {
    public var subject: String
    public var regions: [RecognitionRegionMeta]
    public var retryOfJobId: String?

    public init(subject: String, regions: [RecognitionRegionMeta], retryOfJobId: String? = nil) {
        self.subject = subject
        self.regions = regions
        self.retryOfJobId = retryOfJobId
    }
}

public struct RecognitionAcceptedDTO: Codable, Sendable {
    public var recognitionId: String
    public var jobId: String
    public var status: String?
}

public struct RecognitionRegionDTO: Codable, Sendable {
    public var regionId: String
    public var order: Int
    public var text: String
    public var confidence: Double?
    public var uncertainTokens: [String]
    public var warnings: [String]
}

public struct RecognitionDTO: Codable, Sendable {
    public var id: String
    public var subject: String
    public var status: String
    public var regions: [RecognitionRegionDTO]
    public var ai: AIStatusDTO?
}

public struct ConfirmRecognitionRequest: Codable, Sendable {
    public var subject: String
    public var orderedText: String
    public var edited: Bool

    public init(subject: String, orderedText: String, edited: Bool) {
        self.subject = subject
        self.orderedText = orderedText
        self.edited = edited
    }
}

public struct CreateMathSessionRequest: Codable, Sendable {
    public var recognitionId: String?
    public var questionText: String?
    public var replacesSessionId: String?
    public var switchConfirmed: Bool?

    public init(
        recognitionId: String? = nil,
        questionText: String? = nil,
        replacesSessionId: String? = nil,
        switchConfirmed: Bool? = nil
    ) {
        self.recognitionId = recognitionId
        self.questionText = questionText
        self.replacesSessionId = replacesSessionId
        self.switchConfirmed = switchConfirmed
    }
}

public struct MathSessionDTO: Codable, Sendable {
    public var id: String
    public var status: String
    public var stage: String
    public var questionText: String?
    public var hintLevel: Int?
    public var validAttempts: Int?
    public var unlocked: Bool?
    public var completedSteps: [String]?
    public var version: Int
}

public struct MathOptionDTO: Codable, Sendable, Hashable {
    public var id: String
    public var text: String
}

public struct MathTurnDTO: Codable, Sendable {
    public var stage: String
    public var question: String
    public var options: [MathOptionDTO]?
    public var hintLevel: Int?
    public var knowledgeTags: [String]?
    public var confidence: Double?
    public var allowedActions: [String]?
    public var feedback: String?
}

public struct ReplacedSessionDTO: Codable, Sendable {
    public var id: String
    public var status: String
    public var stage: String
}

public struct MathSessionResponse: Codable, Sendable {
    public var session: MathSessionDTO
    public var turn: MathTurnDTO?
    public var ai: AIStatusDTO?
    public var replacedSession: ReplacedSessionDTO?
    public var checkIn: CheckInDTO?
}

public struct MathTurnRequest: Codable, Sendable {
    public var version: Int
    public var action: String
    public var text: String?
    public var optionId: String?
    public var source: String?

    public init(version: Int, action: String, text: String?, optionId: String?, source: String?) {
        self.version = version
        self.action = action
        self.text = text
        self.optionId = optionId
        self.source = source
    }

    /// B2：语音问问确认后按文本提交，source = voice_on_device，绝不传原声。
    public static func voiceAsk(version: Int, confirmedText: String) -> MathTurnRequest {
        MathTurnRequest(
            version: version,
            action: MathTurnAction.ask.rawValue,
            text: confirmedText,
            optionId: nil,
            source: MathTurnSource.voiceOnDevice.rawValue
        )
    }
}

public struct UnlockMathRequest: Codable, Sendable {
    public var version: Int
    public var intent: String
    public init(version: Int, intent: String) {
        self.version = version
        self.intent = intent
    }
}

public struct MathSolutionStepDTO: Codable, Sendable {
    public var expression: String
    public var reason: String
    public var unit: String?
}

public struct MathSolutionDTO: Codable, Sendable {
    public var problemRestate: String
    public var steps: [MathSolutionStepDTO]
    public var finalAnswer: String
    public var unit: String?
    public var check: String?
}

public struct UnlockMathResponse: Codable, Sendable {
    public var unlocked: Bool
    public var unlockReason: String?
    public var solution: MathSolutionDTO?
}

public struct MathVariantDTO: Codable, Sendable {
    public var id: String
    public var question: String
    public var unit: String?
    public var optional: Bool?

    public init(id: String, question: String, unit: String?, optional: Bool?) {
        self.id = id
        self.question = question
        self.unit = unit
        self.optional = optional
    }
}

public struct MathVariantsResponse: Codable, Sendable {
    public var items: [MathVariantDTO]
    public var ai: AIStatusDTO?
}

public struct DailyPracticeResponse: Codable, Sendable {
    public var variant: MathVariantDTO
}

public struct VariantAttemptRequest: Codable, Sendable {
    public var answer: String
    public var hintUsed: Bool
    public var challengeId: String?
    public var submittedAt: String

    public init(answer: String, hintUsed: Bool, challengeId: String?, submittedAt: String) {
        self.answer = answer
        self.hintUsed = hintUsed
        self.challengeId = challengeId
        self.submittedAt = submittedAt
    }
}

public struct VariantAttemptDTO: Codable, Sendable {
    public var id: String
    public var attemptNo: Int
    public var verdict: String
    public var isFirstValid: Bool
}

public struct MasteryChangeDTO: Codable, Sendable {
    public var mistakeId: String
    public var before: String
    public var after: String
    public var correctStreak: Int
}

public struct ChallengeProgressDTO: Codable, Sendable {
    public var id: String
    public var status: String
}

public struct VariantAttemptResponse: Codable, Sendable {
    public var attempt: VariantAttemptDTO
    public var feedback: String?
    public var unitIssue: Bool?
    public var canViewSolution: Bool?
    public var solution: MathSolutionDTO?
    public var masteryChange: MasteryChangeDTO?
    public var challenge: ChallengeProgressDTO?
    public var checkIn: CheckInDTO?
}

public struct HintResponse: Codable, Sendable {
    public var hint: String
    public var hintUsed: Bool
}

public struct EnglishPhraseDTO: Codable, Sendable, Hashable {
    public var id: String
    public var text: String
    public var meaning: String

    public init(id: String, text: String, meaning: String) {
        self.id = id
        self.text = text
        self.meaning = meaning
    }
}

public struct CreateEnglishSessionRequest: Codable, Sendable {
    public var source: String
    public var recognitionId: String?
    public var phraseId: String?
    public var text: String?

    public init(source: String, recognitionId: String? = nil, phraseId: String? = nil, text: String? = nil) {
        self.source = source
        self.recognitionId = recognitionId
        self.phraseId = phraseId
        self.text = text
    }
}

public struct EnglishSessionDTO: Codable, Sendable {
    public var id: String
    public var accent: String
    public var confirmedText: String
}

public struct EnglishTargetDTO: Codable, Sendable {
    public var id: String
    public var order: Int
    public var text: String
    public var targetType: String
    public var phonetic: String?
}

public struct EnglishSessionResponse: Codable, Sendable {
    public var session: EnglishSessionDTO
    public var targets: [EnglishTargetDTO]
}

public struct AlignmentPairDTO: Codable, Sendable {
    public var target: String?
    public var recognized: String?
    public var confidence: Double?

    public init(target: String?, recognized: String?, confidence: Double?) {
        self.target = target
        self.recognized = recognized
        self.confidence = confidence
    }
}

public struct EnglishAttemptRequest: Codable, Sendable {
    public var targetId: String
    public var recordingMediaId: String
    public var durationMs: Int
    public var recognizedText: String
    public var alignment: [AlignmentPairDTO]
    public var wordConfidencesTrusted: Bool
    public var accuracy: Int?

    public init(
        targetId: String,
        recordingMediaId: String,
        durationMs: Int,
        recognizedText: String,
        alignment: [AlignmentPairDTO],
        wordConfidencesTrusted: Bool,
        accuracy: Int?
    ) {
        self.targetId = targetId
        self.recordingMediaId = recordingMediaId
        self.durationMs = durationMs
        self.recognizedText = recognizedText
        self.alignment = alignment
        self.wordConfidencesTrusted = wordConfidencesTrusted
        self.accuracy = accuracy
    }
}

public struct EnglishComparisonDTO: Codable, Sendable {
    public var target: String
    public var recognized: String?
    public var match: Bool
}

public struct FocusWordDTO: Codable, Sendable, Hashable {
    public var word: String
    public var position: Int
    public var suggestion: String
}

public struct EnglishAttemptDTO: Codable, Sendable {
    public var id: String
    public var validity: String
    public var accuracy: Int?
    public var recognizedText: String?
    public var comparison: [EnglishComparisonDTO]?
    public var focusWords: [FocusWordDTO]?
    public var feedback: String?
}

public struct EnglishAttemptResponse: Codable, Sendable {
    public var attempt: EnglishAttemptDTO
    public var countsTowardPlan: Bool
    public var checkIn: CheckInDTO?
    public var ai: AIStatusDTO?
}

public struct IncompleteVoiceDTO: Codable, Sendable {
    public var mediaId: String
    public var durationSec: Double
}

public struct CreateIncompleteReasonRequest: Codable, Sendable {
    public var businessDate: BusinessDate
    public var targetType: String
    public var targetItemIds: [String]
    public var voiceMediaId: String?
    public var transcript: String?
    public var reasonTag: String?
    public var planVersion: Int
    public var assignmentVersion: Int?
    public var overwriteConfirmed: Bool
    public var version: Int?

    public init(
        businessDate: BusinessDate,
        targetType: String,
        targetItemIds: [String],
        voiceMediaId: String?,
        transcript: String?,
        reasonTag: String?,
        planVersion: Int,
        assignmentVersion: Int?,
        overwriteConfirmed: Bool,
        version: Int? = nil
    ) {
        self.businessDate = businessDate
        self.targetType = targetType
        self.targetItemIds = targetItemIds
        self.voiceMediaId = voiceMediaId
        self.transcript = transcript
        self.reasonTag = reasonTag
        self.planVersion = planVersion
        self.assignmentVersion = assignmentVersion
        self.overwriteConfirmed = overwriteConfirmed
        self.version = version
    }
}

public struct IncompleteReasonDTO: Codable, Sendable {
    public var id: String
    public var targetType: String
    public var targetItemIds: [String]
    public var status: String
    public var version: Int
}

public struct IncompleteReasonResponse: Codable, Sendable {
    public var reason: IncompleteReasonDTO
    public var checkIn: CheckInDTO?
    public var successMessage: String?

    public var displayMessage: String {
        ProductCopy.resolvedSuccessMessage(successMessage)
    }
}

public struct DadNoteEnvelopeDTO: Codable, Sendable {
    public var note: DadNoteDTO?
    public var serverBusinessDate: BusinessDate?
}

public struct DadVoiceClipDTO: Codable, Sendable {
    public var id: String
    public var mediaId: String
    public var scene: String
    public var durationMs: Int
    public var source: String
    public var isActive: Bool
    public var version: Int

    public init(
        id: String,
        mediaId: String,
        scene: String,
        durationMs: Int,
        source: String,
        isActive: Bool,
        version: Int
    ) {
        self.id = id
        self.mediaId = mediaId
        self.scene = scene
        self.durationMs = durationMs
        self.source = source
        self.isActive = isActive
        self.version = version
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        mediaId = try container.decode(String.self, forKey: .mediaId)
        scene = try container.decode(String.self, forKey: .scene)
        durationMs = try container.decodeIfPresent(Int.self, forKey: .durationMs) ?? 0
        source = try container.decodeIfPresent(String.self, forKey: .source) ?? "recorded"
        isActive = try container.decodeIfPresent(Bool.self, forKey: .isActive) ?? true
        version = try container.decodeIfPresent(Int.self, forKey: .version) ?? 1
    }
}

public struct DadPhotoAssetsDTO: Codable, Sendable {
    public var items: [DadPhotoDTO]
    public var assetsVersion: Int
}

public struct DadVoiceClipsDTO: Codable, Sendable {
    public var items: [DadVoiceClipDTO]
    public var assetsVersion: Int
}

public struct MediaUploadDTO: Codable, Sendable {
    public var mediaId: String
    public var status: String
    public var mediaType: String
    public var expiresAt: String?
}

public struct MediaPlaybackDTO: Codable, Sendable {
    public var url: String
    public var audioUrl: String?
    public var expiresAt: String
    public var mediaType: String
    public var durationSec: Double?

    public var playbackURL: String { url.isEmpty ? (audioUrl ?? "") : url }
}

public struct JobFallbackDTO: Codable, Sendable {
    public var action: String
    public var message: String
}

public struct JobDTO: Codable, Sendable {
    public var jobId: String
    public var jobType: String
    public var status: String
    public var degraded: Bool
    public var result: JSONValue?
    public var failureReason: String?
    public var fallback: JobFallbackDTO?
    public var createdAt: String?
    public var finishedAt: String?

    public var isTerminal: Bool {
        status == "succeeded" || status == "failed" || status == "timeout"
    }
}
