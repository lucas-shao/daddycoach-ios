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
}

public struct HomePlanDTO: Codable, Sendable {
    public var state: String
    public var mandatory: [HomePlanItemDTO]
    public var optional: [HomePlanItemDTO]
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
    public var challenge: HomeChallengeDTO
    public var resume: HomeResumeDTO?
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
}

public struct PatchActivityTypeRequest: Codable, Sendable {
    public var version: Int
    public var name: String?
    public var isActive: Bool?
    public var removeFutureItems: Bool?

    public init(version: Int, name: String? = nil, isActive: Bool? = nil, removeFutureItems: Bool? = nil) {
        self.version = version
        self.name = name
        self.isActive = isActive
        self.removeFutureItems = removeFutureItems
    }
}

public struct CheckInMonthDayDTO: Codable, Sendable {
    public var businessDate: BusinessDate
    public var status: String
    public var plannedCount: Int?
    public var completedCount: Int?
    public var futurePlanSummary: JSONValue?
}

public struct CheckInMonthDTO: Codable, Sendable {
    public var month: YearMonth
    public var streakDays: Int
    public var monthCompletedDays: Int
    public var days: [CheckInMonthDayDTO]
}

public struct CheckInDetailItemDTO: Codable, Sendable {
    public var planItemId: String
    public var name: String
    public var status: String
    public var completedAt: String?
    public var result: ActivityResultDTO?
    public var isBreakthrough: Bool?
    public var explained: Bool?
    public var completedLater: Bool?
    public var assignmentNote: String?
}

public struct ActivityResultDTO: Codable, Sendable {
    public var value: Int?
    public var unit: String?
}

public struct CheckInDetailDTO: Codable, Sendable {
    public var businessDate: BusinessDate
    public var checkIn: CheckInDTO
    public var mandatory: [CheckInDetailItemDTO]
    public var optional: [CheckInDetailItemDTO]
    public var activities: [JSONValue]
    public var challenge: HomeChallengeDTO?
    public var dadNote: DadNoteDTO?
}
