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
    public var savedAt: String?
    public var version: Int
    public var transcribe: Bool?
    public var editable: Bool?
    public var revokedAt: String?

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
        editable: Bool? = nil,
        savedAt: String? = nil,
        revokedAt: String? = nil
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
        self.savedAt = savedAt
        self.version = version
        self.transcribe = transcribe
        self.editable = editable
        self.revokedAt = revokedAt
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decodeIfPresent(String.self, forKey: .id) ?? ""
        targetDate = try container.decode(BusinessDate.self, forKey: .targetDate)
        contentType = try container.decodeIfPresent(String.self, forKey: .contentType) ?? "TEXT"
        content = try container.decodeIfPresent(String.self, forKey: .content)
        hasAudio = try container.decodeIfPresent(Bool.self, forKey: .hasAudio) ?? false
        audioMediaId = try container.decodeIfPresent(String.self, forKey: .audioMediaId)
        durationSec = try container.decodeIfPresent(Double.self, forKey: .durationSec)
        transcriptAvailable = try container.decodeIfPresent(Bool.self, forKey: .transcriptAvailable)
        transcript = try container.decodeIfPresent(String.self, forKey: .transcript)
        readAt = try container.decodeIfPresent(String.self, forKey: .readAt)
        playedAt = try container.decodeIfPresent(String.self, forKey: .playedAt)
        savedAt = try container.decodeIfPresent(String.self, forKey: .savedAt)
        version = try container.decodeIfPresent(Int.self, forKey: .version) ?? 0
        transcribe = try container.decodeIfPresent(Bool.self, forKey: .transcribe)
        editable = try container.decodeIfPresent(Bool.self, forKey: .editable)
        revokedAt = try container.decodeIfPresent(String.self, forKey: .revokedAt)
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
    public var items: [HomePlanItemDTO]?
    public var mandatory: [HomePlanItemDTO]
    public var optional: [HomePlanItemDTO]

    public init(
        state: String,
        mandatory: [HomePlanItemDTO],
        optional: [HomePlanItemDTO],
        items: [HomePlanItemDTO]? = nil
    ) {
        self.state = state
        self.mandatory = mandatory
        self.optional = optional
        self.items = items
    }

    public var resolvedItems: [HomePlanItemDTO] {
        PlanItemListPolicy.resolvedHomeItems(items: items, mandatory: mandatory, optional: optional)
    }

    public var isLegacyPayload: Bool { items == nil }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        state = try container.decodeIfPresent(String.self, forKey: .state) ?? "unplanned"
        items = try container.decodeIfPresent([HomePlanItemDTO].self, forKey: .items)
        mandatory = try container.decodeIfPresent([HomePlanItemDTO].self, forKey: .mandatory) ?? []
        optional = try container.decodeIfPresent([HomePlanItemDTO].self, forKey: .optional) ?? []
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(state, forKey: .state)
        try container.encodeIfPresent(items, forKey: .items)
        try container.encode(mandatory, forKey: .mandatory)
        try container.encode(optional, forKey: .optional)
    }

    private enum CodingKeys: String, CodingKey {
        case state, items, mandatory, optional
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
    public var targetType: String?
    public var targetItemIds: [String]
    public var status: String
    public var version: Int
    public var transcript: String?
    public var reasonTag: String?
    public var hasVoice: Bool?
    public var durationSec: Double?
    public var contentDeleted: Bool?

    public init(
        id: String,
        targetItemIds: [String],
        status: String,
        version: Int,
        transcript: String? = nil,
        reasonTag: String? = nil,
        hasVoice: Bool? = nil,
        durationSec: Double? = nil,
        contentDeleted: Bool? = nil,
        targetType: String? = nil
    ) {
        self.id = id
        self.targetType = targetType
        self.targetItemIds = targetItemIds
        self.status = status
        self.version = version
        self.transcript = transcript
        self.reasonTag = reasonTag
        self.hasVoice = hasVoice
        self.durationSec = durationSec
        self.contentDeleted = contentDeleted
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        targetType = try container.decodeIfPresent(String.self, forKey: .targetType)
        targetItemIds = try container.decodeIfPresent([String].self, forKey: .targetItemIds) ?? []
        status = try container.decodeIfPresent(String.self, forKey: .status) ?? "active"
        version = try container.decodeIfPresent(Int.self, forKey: .version) ?? 1
        transcript = try container.decodeIfPresent(String.self, forKey: .transcript)
        reasonTag = try container.decodeIfPresent(String.self, forKey: .reasonTag)
        hasVoice = try container.decodeIfPresent(Bool.self, forKey: .hasVoice)
        durationSec = try container.decodeIfPresent(Double.self, forKey: .durationSec)
        contentDeleted = try container.decodeIfPresent(Bool.self, forKey: .contentDeleted)
    }

    public var isContentDeleted: Bool { contentDeleted == true }

    /// 已删除内容不回显原文、标签或语音。
    public var sanitizedForDisplay: HomeIncompleteReasonDTO {
        guard isContentDeleted else { return self }
        var next = self
        next.transcript = nil
        next.reasonTag = nil
        next.hasVoice = false
        next.durationSec = nil
        return next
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
    public var latestDadTextNote: DadNoteDTO?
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
        challengeSummary: JSONValue? = nil,
        latestDadTextNote: DadNoteDTO? = nil
    ) {
        self.businessDate = businessDate
        self.greeting = greeting
        self.dadNote = dadNote
        self.latestDadTextNote = latestDadTextNote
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
        latestDadTextNote = try container.decodeIfPresent(DadNoteDTO.self, forKey: .latestDadTextNote)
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

    public init(
        id: String,
        activityTypeId: String,
        code: String,
        name: String,
        requirementType: String = RequirementType.mandatory.rawValue,
        displayOrder: Int = 0,
        status: String = PlanItemStatus.pending.rawValue,
        locked: Bool = false
    ) {
        self.id = id
        self.activityTypeId = activityTypeId
        self.code = code
        self.name = name
        self.requirementType = requirementType
        self.displayOrder = displayOrder
        self.status = status
        self.locked = locked
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decodeIfPresent(String.self, forKey: .id) ?? ""
        activityTypeId = try container.decodeIfPresent(String.self, forKey: .activityTypeId) ?? ""
        code = try container.decodeIfPresent(String.self, forKey: .code) ?? ""
        name = try container.decodeIfPresent(String.self, forKey: .name) ?? ""
        requirementType = try container.decodeIfPresent(String.self, forKey: .requirementType) ?? RequirementType.mandatory.rawValue
        displayOrder = try container.decodeIfPresent(Int.self, forKey: .displayOrder) ?? 0
        let rawStatus = try container.decodeIfPresent(String.self, forKey: .status) ?? PlanItemStatus.pending.rawValue
        status = PlanItemListPolicy.normalizedStatus(rawStatus)
        locked = try container.decodeIfPresent(Bool.self, forKey: .locked) ?? false
    }
}

public struct WeeklyPlanDayDTO: Codable, Sendable {
    public var businessDate: BusinessDate
    public var editable: Bool
    public var isRestDay: Bool
    public var items: [WeeklyPlanItemDTO]
    public var mandatoryCount: Int
    public var poolCount: Int
    public var expectedDrawCount: Int

    public init(
        businessDate: BusinessDate,
        editable: Bool,
        isRestDay: Bool,
        items: [WeeklyPlanItemDTO],
        mandatoryCount: Int? = nil,
        poolCount: Int = 0,
        expectedDrawCount: Int = 0
    ) {
        self.businessDate = businessDate
        self.editable = editable
        self.isRestDay = isRestDay
        self.items = items
        self.mandatoryCount = mandatoryCount ?? items.count
        self.poolCount = poolCount
        self.expectedDrawCount = expectedDrawCount
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        businessDate = try container.decode(BusinessDate.self, forKey: .businessDate)
        editable = try container.decodeIfPresent(Bool.self, forKey: .editable) ?? true
        isRestDay = try container.decodeIfPresent(Bool.self, forKey: .isRestDay) ?? false
        items = try container.decodeIfPresent([WeeklyPlanItemDTO].self, forKey: .items) ?? []
        mandatoryCount = try container.decodeIfPresent(Int.self, forKey: .mandatoryCount) ?? items.count
        poolCount = try container.decodeIfPresent(Int.self, forKey: .poolCount) ?? 0
        expectedDrawCount = try container.decodeIfPresent(Int.self, forKey: .expectedDrawCount) ?? 0
    }
}

public struct WeeklyPlanDTO: Codable, Sendable {
    public var weekStart: BusinessDate
    public var weekEnd: BusinessDate
    public var status: String?
    public var version: Int
    public var editable: Bool
    public var days: [WeeklyPlanDayDTO]

    public init(
        weekStart: BusinessDate,
        weekEnd: BusinessDate,
        status: String? = nil,
        version: Int,
        editable: Bool,
        days: [WeeklyPlanDayDTO]
    ) {
        self.weekStart = weekStart
        self.weekEnd = weekEnd
        self.status = status
        self.version = version
        self.editable = editable
        self.days = days
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        weekStart = try container.decode(BusinessDate.self, forKey: .weekStart)
        weekEnd = try container.decodeIfPresent(BusinessDate.self, forKey: .weekEnd) ?? weekStart
        status = try container.decodeIfPresent(String.self, forKey: .status)
        version = try container.decodeIfPresent(Int.self, forKey: .version) ?? 0
        editable = try container.decodeIfPresent(Bool.self, forKey: .editable) ?? true
        days = try container.decodeIfPresent([WeeklyPlanDayDTO].self, forKey: .days) ?? []
    }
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

    public init(
        activityTypeId: String,
        requirementType: String = RequirementType.mandatory.rawValue,
        conflict: String? = nil
    ) {
        self.activityTypeId = activityTypeId
        self.requirementType = requirementType
        self.conflict = conflict
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        activityTypeId = try container.decode(String.self, forKey: .activityTypeId)
        requirementType = try container.decodeIfPresent(String.self, forKey: .requirementType) ?? RequirementType.mandatory.rawValue
        conflict = try container.decodeIfPresent(String.self, forKey: .conflict)
    }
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
    public var sortOrder: Int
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
        version: Int,
        sortOrder: Int = 0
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
        self.sortOrder = sortOrder
        self.version = version
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        code = try container.decode(String.self, forKey: .code)
        name = try container.decode(String.self, forKey: .name)
        category = try container.decode(String.self, forKey: .category)
        iconKey = try container.decode(String.self, forKey: .iconKey)
        metricType = try container.decode(String.self, forKey: .metricType)
        unit = try container.decodeIfPresent(String.self, forKey: .unit)
        pbEnabled = try container.decode(Bool.self, forKey: .pbEnabled)
        softLimit = try container.decodeIfPresent(Int.self, forKey: .softLimit)
        hardLimit = try container.decodeIfPresent(Int.self, forKey: .hardLimit)
        isPreset = try container.decode(Bool.self, forKey: .isPreset)
        isActive = try container.decode(Bool.self, forKey: .isActive)
        sortOrder = try container.decodeIfPresent(Int.self, forKey: .sortOrder) ?? 0
        version = try container.decode(Int.self, forKey: .version)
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
    public var sortOrder: Int?
    public var metricType: String?
    public var unit: String?
    public var isActive: Bool?
    public var removeFutureItems: Bool?

    public init(
        version: Int,
        name: String? = nil,
        iconKey: String? = nil,
        sortOrder: Int? = nil,
        metricType: String? = nil,
        unit: String? = nil,
        isActive: Bool? = nil,
        removeFutureItems: Bool? = nil
    ) {
        self.version = version
        self.name = name
        self.iconKey = iconKey
        self.sortOrder = sortOrder
        self.metricType = metricType
        self.unit = unit
        self.isActive = isActive
        self.removeFutureItems = removeFutureItems
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(version, forKey: .version)
        try container.encodeIfPresent(name, forKey: .name)
        try container.encodeIfPresent(iconKey, forKey: .iconKey)
        try container.encodeIfPresent(sortOrder, forKey: .sortOrder)
        try container.encodeIfPresent(metricType, forKey: .metricType)
        try container.encodeIfPresent(unit, forKey: .unit)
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
    public var activityTypeId: String?
    public var code: String?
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
        assignmentNote: String?,
        activityTypeId: String? = nil,
        code: String? = nil
    ) {
        self.planItemId = planItemId
        self.activityTypeId = activityTypeId
        self.code = code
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

    public init(value: Int?, unit: String?) {
        self.value = value
        self.unit = unit
    }
}

public struct CheckInActivityDTO: Codable, Sendable, Hashable {
    public var id: String
    public var activityTypeId: String?
    public var activityCode: String?
    public var name: String?
    public var value: Int?
    public var unit: String?
    public var metricType: String?
    public var completedAt: String?
    public var businessDate: BusinessDate?
    public var source: String?
    public var planItemId: String?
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
        version: Int? = nil,
        activityCode: String? = nil,
        planItemId: String? = nil,
        metricType: String? = nil
    ) {
        self.id = id
        self.activityTypeId = activityTypeId
        self.activityCode = activityCode
        self.name = name
        self.value = value
        self.unit = unit
        self.metricType = metricType
        self.completedAt = completedAt
        self.businessDate = businessDate
        self.source = source
        self.planItemId = planItemId
        self.isBreakthrough = isBreakthrough
        self.version = version
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: FlexibleCodingKey.self)
        id = container.decodeFirstPresent(String.self, keys: ["id"]) ?? ""
        activityTypeId = container.decodeFirstPresent(
            String.self,
            keys: ["activityTypeId", "activity_type_id"]
        )
        activityCode = container.decodeFirstPresent(
            String.self,
            keys: ["activityCode", "activity_code", "code"]
        )
        name = container.decodeFirstPresent(
            String.self,
            keys: ["name", "activityName", "activity_name"]
        )
        value = container.decodeFirstPresent(Int.self, keys: ["value"])
        unit = container.decodeFirstPresent(String.self, keys: ["unit"])
        metricType = container.decodeFirstPresent(String.self, keys: ["metricType", "metric_type"])
        completedAt = container.decodeFirstPresent(String.self, keys: ["completedAt", "completed_at"])
        if let rawDate = container.decodeFirstPresent(String.self, keys: ["businessDate", "business_date"]) {
            businessDate = BusinessDate(iso: rawDate)
        } else {
            businessDate = nil
        }
        source = container.decodeFirstPresent(String.self, keys: ["source"])
        planItemId = container.decodeFirstPresent(String.self, keys: ["planItemId", "plan_item_id"])
        isBreakthrough = container.decodeFirstPresent(Bool.self, keys: ["isBreakthrough", "is_breakthrough"])
        version = container.decodeFirstPresent(Int.self, keys: ["version"])
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: FlexibleCodingKey.self)
        try container.encode(id, forKey: FlexibleCodingKey("id"))
        try container.encodeIfPresent(activityTypeId, forKey: FlexibleCodingKey("activityTypeId"))
        try container.encodeIfPresent(activityCode, forKey: FlexibleCodingKey("activityCode"))
        try container.encodeIfPresent(name, forKey: FlexibleCodingKey("name"))
        try container.encodeIfPresent(value, forKey: FlexibleCodingKey("value"))
        try container.encodeIfPresent(unit, forKey: FlexibleCodingKey("unit"))
        try container.encodeIfPresent(metricType, forKey: FlexibleCodingKey("metricType"))
        try container.encodeIfPresent(completedAt, forKey: FlexibleCodingKey("completedAt"))
        try container.encodeIfPresent(businessDate, forKey: FlexibleCodingKey("businessDate"))
        try container.encodeIfPresent(source, forKey: FlexibleCodingKey("source"))
        try container.encodeIfPresent(planItemId, forKey: FlexibleCodingKey("planItemId"))
        try container.encodeIfPresent(isBreakthrough, forKey: FlexibleCodingKey("isBreakthrough"))
        try container.encodeIfPresent(version, forKey: FlexibleCodingKey("version"))
    }
}

struct FlexibleCodingKey: CodingKey, Hashable {
    var stringValue: String
    var intValue: Int?

    init(_ stringValue: String) {
        self.stringValue = stringValue
        self.intValue = nil
    }

    init?(stringValue: String) {
        self.init(stringValue)
    }

    init?(intValue: Int) {
        self.stringValue = String(intValue)
        self.intValue = intValue
    }
}

extension KeyedDecodingContainer where Key == FlexibleCodingKey {
    func decodeFirstPresent<T: Decodable>(_ type: T.Type, keys: [String]) -> T? {
        for key in keys {
            let codingKey = FlexibleCodingKey(key)
            if contains(codingKey), let value = try? decodeIfPresent(T.self, forKey: codingKey) {
                return value
            }
        }
        return nil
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
    public var items: [CheckInDetailItemDTO]?
    public var mandatory: [CheckInDetailItemDTO]
    public var optional: [CheckInDetailItemDTO]
    public var activities: [CheckInActivityDTO]
    public var challenge: CheckInChallengeDTO?
    public var dadNote: DadNoteDTO?
    /// `nil` means the field was omitted (older servers). `[]` means the server sent an empty list.
    public var incompleteReasons: [HomeIncompleteReasonDTO]?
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
        learningSummary: JSONValue? = nil,
        items: [CheckInDetailItemDTO]? = nil,
        incompleteReasons: [HomeIncompleteReasonDTO]? = []
    ) {
        self.businessDate = businessDate
        self.checkIn = checkIn
        self.items = items
        self.mandatory = mandatory
        self.optional = optional
        self.activities = activities
        self.challenge = challenge
        self.dadNote = dadNote
        self.incompleteReasons = incompleteReasons
        self.mathSummary = mathSummary
        self.englishSummary = englishSummary
        self.challengeSummary = challengeSummary
        self.learningSummary = learningSummary
    }

    public var resolvedItems: [CheckInDetailItemDTO] {
        PlanItemListPolicy.resolvedCheckInItems(items: items, mandatory: mandatory, optional: optional)
    }

    public var resolvedIncompleteReasons: [HomeIncompleteReasonDTO] {
        incompleteReasons ?? []
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        businessDate = try container.decode(BusinessDate.self, forKey: .businessDate)
        checkIn = try container.decode(CheckInDTO.self, forKey: .checkIn)
        items = try container.decodeIfPresent([CheckInDetailItemDTO].self, forKey: .items)
        mandatory = try container.decodeIfPresent([CheckInDetailItemDTO].self, forKey: .mandatory) ?? []
        optional = try container.decodeIfPresent([CheckInDetailItemDTO].self, forKey: .optional) ?? []
        activities = try container.decodeIfPresent([CheckInActivityDTO].self, forKey: .activities) ?? []
        challenge = try container.decodeIfPresent(CheckInChallengeDTO.self, forKey: .challenge)
        dadNote = try container.decodeIfPresent(DadNoteDTO.self, forKey: .dadNote)
        incompleteReasons = try container.decodeIfPresent([HomeIncompleteReasonDTO].self, forKey: .incompleteReasons)
        mathSummary = try container.decodeIfPresent(JSONValue.self, forKey: .mathSummary)
        englishSummary = try container.decodeIfPresent(JSONValue.self, forKey: .englishSummary)
        challengeSummary = try container.decodeIfPresent(JSONValue.self, forKey: .challengeSummary)
        learningSummary = try container.decodeIfPresent(JSONValue.self, forKey: .learningSummary)
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(businessDate, forKey: .businessDate)
        try container.encode(checkIn, forKey: .checkIn)
        try container.encodeIfPresent(items, forKey: .items)
        try container.encode(mandatory, forKey: .mandatory)
        try container.encode(optional, forKey: .optional)
        try container.encode(activities, forKey: .activities)
        try container.encodeIfPresent(challenge, forKey: .challenge)
        try container.encodeIfPresent(dadNote, forKey: .dadNote)
        try container.encodeIfPresent(incompleteReasons, forKey: .incompleteReasons)
        try container.encodeIfPresent(mathSummary, forKey: .mathSummary)
        try container.encodeIfPresent(englishSummary, forKey: .englishSummary)
        try container.encodeIfPresent(challengeSummary, forKey: .challengeSummary)
        try container.encodeIfPresent(learningSummary, forKey: .learningSummary)
    }

    private enum CodingKeys: String, CodingKey {
        case businessDate, checkIn, items, mandatory, optional, activities
        case challenge, dadNote, incompleteReasons, mathSummary, englishSummary, challengeSummary, learningSummary
    }
}
