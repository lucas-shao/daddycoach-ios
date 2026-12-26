import Domain
import Foundation

public struct GreetingDTO: Codable, Sendable, Hashable {
    public var date: BusinessDate
    public var greetingText: String
    public var quoteText: String
    public var quoteAuthor: String
    public var funnyTwist: String
    public var source: String
}

public struct DadNoteDTO: Codable, Sendable, Hashable {
    public var id: String
    public var targetDate: BusinessDate
    public var contentType: String
    public var content: String?
    public var hasAudio: Bool
    public var audioMediaId: String?
    public var durationSec: Double?
    public var transcriptAvailable: Bool?
    public var transcript: String?
    public var readAt: String?
    public var playedAt: String?
    public var version: Int
    public var transcribe: Bool?
    public var editable: Bool?

    public init(
        id: String,
        targetDate: BusinessDate,
        contentType: String,
        content: String?,
        hasAudio: Bool,
        audioMediaId: String?,
        durationSec: Double?,
        transcriptAvailable: Bool?,
        transcript: String?,
        readAt: String?,
        playedAt: String?,
        version: Int,
        transcribe: Bool? = nil,
        editable: Bool? = nil
    ) {
        self.id = id
        self.targetDate = targetDate
        self.contentType = contentType
        self.content = content
        self.hasAudio = hasAudio
        self.audioMediaId = audioMediaId
        self.durationSec = durationSec
        self.transcriptAvailable = transcriptAvailable
        self.transcript = transcript
        self.readAt = readAt
        self.playedAt = playedAt
        self.version = version
        self.transcribe = transcribe
        self.editable = editable
    }

    public var showsTranscript: Bool {
        TranscriptPolicy.shouldRenderTranscript(
            transcriptAvailable: transcriptAvailable,
            transcript: transcript
        )
    }
}

public struct HomePlanItemDTO: Codable, Sendable, Hashable {
    public var planItemId: String
    public var activityTypeId: String
    public var code: String
    public var name: String
    public var status: String
    public var explained: Bool
    public var completedLater: Bool

    public init(
        planItemId: String,
        activityTypeId: String,
        code: String,
        name: String,
        status: String,
        explained: Bool,
        completedLater: Bool
    ) {
        self.planItemId = planItemId
        self.activityTypeId = activityTypeId
        self.code = code
        self.name = name
        self.status = status
        self.explained = explained
        self.completedLater = completedLater
    }
}

public struct HomePlanDTO: Codable, Sendable {
    public var state: String
    public var mandatory: [HomePlanItemDTO]
    public var optional: [HomePlanItemDTO]

    public init(state: String, mandatory: [HomePlanItemDTO], optional: [HomePlanItemDTO]) {
        self.state = state
        self.mandatory = mandatory
        self.optional = optional
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        state = try container.decodeIfPresent(String.self, forKey: .state) ?? "unplanned"
        mandatory = try container.decodeIfPresent([HomePlanItemDTO].self, forKey: .mandatory) ?? []
        optional = try container.decodeIfPresent([HomePlanItemDTO].self, forKey: .optional) ?? []
    }
}

public struct CheckInDTO: Codable, Sendable, Hashable {
    public var status: String
    public var plannedCount: Int?
    public var completedCount: Int?
    public var checkedInAt: String?
    public var streakDays: Int?
    public var version: Int?
}

public struct ReplacementHistoryDTO: Codable, Sendable, Hashable {
    public var fromItemId: String
    public var toItemId: String
    public var at: String
}

public struct HomeOptionalAssignmentDTO: Codable, Sendable {
    public var id: String
    public var assignedItemIds: [String]
    public var startedItemIds: [String]
    public var swapRemaining: Int
    public var swapUsed: Bool
    public var locked: Bool
    public var version: Int
    public var replacementHistory: [ReplacementHistoryDTO]
}

public struct HomeIncompleteReasonDTO: Codable, Sendable, Hashable {
    public var id: String
    public var targetItemIds: [String]
    public var status: String
    public var version: Int

    public init(id: String, targetItemIds: [String], status: String, version: Int) {
        self.id = id
        self.targetItemIds = targetItemIds
        self.status = status
        self.version = version
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        targetItemIds = try container.decode([String].self, forKey: .targetItemIds)
        status = try container.decode(String.self, forKey: .status)
        version = try container.decodeIfPresent(Int.self, forKey: .version) ?? 1
    }
}

public struct HomeChallengeDTO: Codable, Sendable {
    public var available: Bool
    public var total: Int
    public var completed: Int

    public init(available: Bool = false, total: Int, completed: Int) {
        self.available = available
        self.total = total
        self.completed = completed
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        available = try container.decodeIfPresent(Bool.self, forKey: .available) ?? false
        total = try container.decodeIfPresent(Int.self, forKey: .total) ?? 0
        completed = try container.decodeIfPresent(Int.self, forKey: .completed) ?? 0
    }
}

public struct HomeResumeDTO: Codable, Sendable {
    public var mathSessionId: String?
    public var stage: String?
}

public struct HomeDTO: Codable, Sendable {
    public var businessDate: BusinessDate
    public var greeting: GreetingDTO
    public var dadNote: DadNoteDTO?
    public var plan: HomePlanDTO
    public var checkIn: CheckInDTO
    public var optionalAssignment: HomeOptionalAssignmentDTO?
    public var incompleteReasons: [HomeIncompleteReasonDTO]
    public var challenge: HomeChallengeDTO?
    public var resume: HomeResumeDTO?
    public var mathSummary: JSONValue?
    public var englishSummary: JSONValue?
    public var challengeSummary: JSONValue?

    public init(
        businessDate: BusinessDate,
        greeting: GreetingDTO,
        dadNote: DadNoteDTO?,
        plan: HomePlanDTO,
        checkIn: CheckInDTO,
        optionalAssignment: HomeOptionalAssignmentDTO?,
        incompleteReasons: [HomeIncompleteReasonDTO],
        challenge: HomeChallengeDTO?,
        resume: HomeResumeDTO?,
        mathSummary: JSONValue? = nil,
        englishSummary: JSONValue? = nil,
        challengeSummary: JSONValue? = nil
    ) {
        self.businessDate = businessDate
        self.greeting = greeting
        self.dadNote = dadNote
        self.plan = plan
        self.checkIn = checkIn
        self.optionalAssignment = optionalAssignment
        self.incompleteReasons = incompleteReasons
        self.challenge = challenge
        self.resume = resume
        self.mathSummary = mathSummary
        self.englishSummary = englishSummary
        self.challengeSummary = challengeSummary
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        businessDate = try container.decode(BusinessDate.self, forKey: .businessDate)
        greeting = try container.decode(GreetingDTO.self, forKey: .greeting)
        dadNote = try container.decodeIfPresent(DadNoteDTO.self, forKey: .dadNote)
        plan = try container.decode(HomePlanDTO.self, forKey: .plan)
        checkIn = try container.decode(CheckInDTO.self, forKey: .checkIn)
        optionalAssignment = try container.decodeIfPresent(HomeOptionalAssignmentDTO.self, forKey: .optionalAssignment)
        incompleteReasons = try container.decodeIfPresent([HomeIncompleteReasonDTO].self, forKey: .incompleteReasons) ?? []
        challenge = try container.decodeIfPresent(HomeChallengeDTO.self, forKey: .challenge)
        resume = try container.decodeIfPresent(HomeResumeDTO.self, forKey: .resume)
        mathSummary = try container.decodeIfPresent(JSONValue.self, forKey: .mathSummary)
        englishSummary = try container.decodeIfPresent(JSONValue.self, forKey: .englishSummary)
        challengeSummary = try container.decodeIfPresent(JSONValue.self, forKey: .challengeSummary)
    }
}

public struct GreetingsTodayDTO: Codable, Sendable {
    public var today: GreetingDTO
    public var upcoming: [GreetingDTO]
}

public struct WeeklyPlanItemDTO: Codable, Sendable, Hashable {
    public var id: String
    public var activityTypeId: String
    public var code: String
    public var name: String
    public var requirementType: String
    public var displayOrder: Int
    public var status: String
    public var locked: Bool
}

public struct WeeklyPlanDayDTO: Codable, Sendable {
    public var businessDate: BusinessDate
    public var editable: Bool
    public var isRestDay: Bool
    public var items: [WeeklyPlanItemDTO]
    public var mandatoryCount: Int
    public var poolCount: Int
    public var expectedDrawCount: Int
}

public struct WeeklyPlanDTO: Codable, Sendable {
    public var weekStart: BusinessDate
    public var weekEnd: BusinessDate
    public var status: String?
    public var version: Int
    public var editable: Bool
    public var days: [WeeklyPlanDayDTO]
}

public struct PutWeeklyPlanItem: Codable, Sendable {
    public var activityTypeId: String
    public var requirementType: String
    public init(activityTypeId: String, requirementType: String) {
        self.activityTypeId = activityTypeId
        self.requirementType = requirementType
    }
}

public struct PutWeeklyPlanDay: Codable, Sendable {
    public var businessDate: BusinessDate
    public var items: [PutWeeklyPlanItem]
    public init(businessDate: BusinessDate, items: [PutWeeklyPlanItem]) {
        self.businessDate = businessDate
        self.items = items
    }
}

public struct PutWeeklyPlanRequest: Codable, Sendable {
    public var version: Int
    public var copiedFromWeekStart: BusinessDate?
    public var days: [PutWeeklyPlanDay]

    public init(version: Int, copiedFromWeekStart: BusinessDate?, days: [PutWeeklyPlanDay]) {
        self.version = version
        self.copiedFromWeekStart = copiedFromWeekStart
        self.days = days
    }
}

public struct CopyPreviewRequest: Codable, Sendable {
    public var mode: String
    public init(mode: String) { self.mode = mode }
}

public struct CopyPreviewItemDTO: Codable, Sendable {
    public var activityTypeId: String
    public var requirementType: String
    public var conflict: String?
}

public struct CopyPreviewDayDTO: Codable, Sendable {
    public var businessDate: BusinessDate
    public var items: [CopyPreviewItemDTO]
}

public struct CopyPreviewDTO: Codable, Sendable {
    public var sourceWeekStart: BusinessDate
    public var skippedInactiveCount: Int
    public var days: [CopyPreviewDayDTO]
}

public struct ActivityTypeDTO: Codable, Sendable, Hashable {
    public var id: String
    public var code: String
    public var name: String
    public var category: String
    public var iconKey: String
    public var metricType: String
    public var unit: String?
    public var pbEnabled: Bool
    public var softLimit: Int?
    public var hardLimit: Int?
    public var isPreset: Bool
    public var isActive: Bool
    public var version: Int

    public init(
        id: String,
        code: String,
        name: String,
        category: String,
        iconKey: String,
        metricType: String,
        unit: String?,
        pbEnabled: Bool,
        softLimit: Int?,
        hardLimit: Int?,
        isPreset: Bool,
        isActive: Bool,
        version: Int
    ) {
        self.id = id
        self.code = code
        self.name = name
        self.category = category
        self.iconKey = iconKey
        self.metricType = metricType
        self.unit = unit
        self.pbEnabled = pbEnabled
        self.softLimit = softLimit
        self.hardLimit = hardLimit
        self.isPreset = isPreset
        self.isActive = isActive
        self.version = version
    }
}

public struct CreateActivityTypeRequest: Codable, Sendable {
    public var name: String
    public var iconKey: String
    public var metricType: String
    public var unit: String?

    public init(name: String, iconKey: String, metricType: String, unit: String?) {
        self.name = name
        self.iconKey = iconKey
        self.metricType = metricType
        self.unit = unit
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(name, forKey: .name)
        try container.encode(iconKey, forKey: .iconKey)
        try container.encode(metricType, forKey: .metricType)
        try container.encodeIfPresent(unit, forKey: .unit)
    }
}

public struct PatchActivityTypeRequest: Codable, Sendable {
    public var version: Int
    public var name: String?
    public var iconKey: String?
    public var isActive: Bool?
    public var removeFutureItems: Bool?

    public init(
        version: Int,
        name: String? = nil,
        iconKey: String? = nil,
        isActive: Bool? = nil,
        removeFutureItems: Bool? = nil
    ) {
        self.version = version
        self.name = name
        self.iconKey = iconKey
        self.isActive = isActive
        self.removeFutureItems = removeFutureItems
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(version, forKey: .version)
        try container.encodeIfPresent(name, forKey: .name)
        try container.encodeIfPresent(iconKey, forKey: .iconKey)
        try container.encodeIfPresent(isActive, forKey: .isActive)
        try container.encodeIfPresent(removeFutureItems, forKey: .removeFutureItems)
    }
}

public struct CheckInMonthDayDTO: Codable, Sendable {
    public var businessDate: BusinessDate
    public var status: String
    public var plannedCount: Int?
    public var completedCount: Int?
    public var futurePlanSummary: JSONValue?

    public init(
        businessDate: BusinessDate,
        status: String,
        plannedCount: Int? = nil,
        completedCount: Int? = nil,
        futurePlanSummary: JSONValue? = nil
    ) {
        self.businessDate = businessDate
        self.status = status
        self.plannedCount = plannedCount
        self.completedCount = completedCount
        self.futurePlanSummary = futurePlanSummary
    }
}

public struct CheckInMonthDTO: Codable, Sendable {
    public var month: YearMonth
    public var streakDays: Int
    public var monthCompletedDays: Int
    public var days: [CheckInMonthDayDTO]

    public init(month: YearMonth, streakDays: Int, monthCompletedDays: Int, days: [CheckInMonthDayDTO]) {
        self.month = month
        self.streakDays = streakDays
        self.monthCompletedDays = monthCompletedDays
        self.days = days
    }
}

public struct CheckInDetailItemDTO: Codable, Sendable, Hashable {
    public var planItemId: String
    public var name: String
    public var status: String
    public var completedAt: String?
    public var result: ActivityResultDTO?
    public var isBreakthrough: Bool?
    public var explained: Bool?
    public var completedLater: Bool?
    public var assignmentNote: String?

    public init(
        planItemId: String,
        name: String,
        status: String,
        completedAt: String?,
        result: ActivityResultDTO?,
        isBreakthrough: Bool?,
        explained: Bool?,
        completedLater: Bool?,
        assignmentNote: String?
    ) {
        self.planItemId = planItemId
        self.name = name
        self.status = status
        self.completedAt = completedAt
        self.result = result
        self.isBreakthrough = isBreakthrough
        self.explained = explained
        self.completedLater = completedLater
        self.assignmentNote = assignmentNote
    }
}

public struct ActivityResultDTO: Codable, Sendable, Hashable {
    public var value: Int?
    public var unit: String?
}

public struct CheckInActivityDTO: Codable, Sendable, Hashable {
    public var id: String
    public var activityTypeId: String?
    public var name: String?
    public var value: Int?
    public var unit: String?
    public var completedAt: String?
    public var businessDate: BusinessDate?
    public var source: String?
    public var isBreakthrough: Bool?
    public var version: Int?

    public init(
        id: String,
        activityTypeId: String? = nil,
        name: String? = nil,
        value: Int? = nil,
        unit: String? = nil,
        completedAt: String? = nil,
        businessDate: BusinessDate? = nil,
        source: String? = nil,
        isBreakthrough: Bool? = nil,
        version: Int? = nil
    ) {
        self.id = id
        self.activityTypeId = activityTypeId
        self.name = name
        self.value = value
        self.unit = unit
        self.completedAt = completedAt
        self.businessDate = businessDate
        self.source = source
        self.isBreakthrough = isBreakthrough
        self.version = version
    }
}

public struct CheckInChallengeDTO: Codable, Sendable, Hashable {
    public var available: Bool?
    public var total: Int
    public var completed: Int
}

public struct CheckInDetailDTO: Codable, Sendable {
    public var businessDate: BusinessDate
    public var checkIn: CheckInDTO
    public var mandatory: [CheckInDetailItemDTO]
    public var optional: [CheckInDetailItemDTO]
    public var activities: [CheckInActivityDTO]
    public var challenge: CheckInChallengeDTO?
    public var dadNote: DadNoteDTO?
    public var mathSummary: JSONValue?
    public var englishSummary: JSONValue?
    public var challengeSummary: JSONValue?
    public var learningSummary: JSONValue?

    public init(
        businessDate: BusinessDate,
        checkIn: CheckInDTO,
        mandatory: [CheckInDetailItemDTO],
        optional: [CheckInDetailItemDTO],
        activities: [CheckInActivityDTO],
        challenge: CheckInChallengeDTO?,
        dadNote: DadNoteDTO?,
        mathSummary: JSONValue? = nil,
        englishSummary: JSONValue? = nil,
        challengeSummary: JSONValue? = nil,
        learningSummary: JSONValue? = nil
    ) {
        self.businessDate = businessDate
        self.checkIn = checkIn
        self.mandatory = mandatory
        self.optional = optional
        self.activities = activities
        self.challenge = challenge
        self.dadNote = dadNote
        self.mathSummary = mathSummary
        self.englishSummary = englishSummary
        self.challengeSummary = challengeSummary
        self.learningSummary = learningSummary
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        businessDate = try container.decode(BusinessDate.self, forKey: .businessDate)
        checkIn = try container.decode(CheckInDTO.self, forKey: .checkIn)
        mandatory = try container.decodeIfPresent([CheckInDetailItemDTO].self, forKey: .mandatory) ?? []
        optional = try container.decodeIfPresent([CheckInDetailItemDTO].self, forKey: .optional) ?? []
        activities = try container.decodeIfPresent([CheckInActivityDTO].self, forKey: .activities) ?? []
        challenge = try container.decodeIfPresent(CheckInChallengeDTO.self, forKey: .challenge)
        dadNote = try container.decodeIfPresent(DadNoteDTO.self, forKey: .dadNote)
        mathSummary = try container.decodeIfPresent(JSONValue.self, forKey: .mathSummary)
        englishSummary = try container.decodeIfPresent(JSONValue.self, forKey: .englishSummary)
        challengeSummary = try container.decodeIfPresent(JSONValue.self, forKey: .challengeSummary)
        learningSummary = try container.decodeIfPresent(JSONValue.self, forKey: .learningSummary)
    }
}
