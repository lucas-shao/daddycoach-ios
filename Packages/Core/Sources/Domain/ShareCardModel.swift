import Foundation

/// 分享卡只读展示模型。只包含可公开字段，不含昵称、内部 ID、照片或留言。
public enum ShareCardKind: String, Equatable, Sendable, Hashable {
    case singleNormal
    case singlePB
    case dailySummary
}

public enum ShareCardIllustration: String, Equatable, Sendable, Hashable {
    case piano
    case dance
    case rope
    case juggling
    case englishDaily
    case reading
    case pianoHero
    case ropeHero
    case star
    case brush
    case book
    case music
    case pencil
    case leaf
    case heart
    case flag
    case paint
    case run
    case swim
    case bike
}

public enum ShareCardConfirmation: String, Equatable, Sendable, Hashable {
    case confirmed
    case offlinePending
}

public enum ShareCardPlanSource: String, Equatable, Sendable, Hashable {
    case mandatory
    case optional
    case extra
}

public enum ShareCardSummaryLayout: Equatable, Sendable, Hashable {
    case one
    case twoToThree(count: Int)
    case fourToSix(count: Int)
    case sevenPlus(remaining: Int)

    public static func bucket(itemCount: Int) -> ShareCardSummaryLayout {
        switch itemCount {
        case ...1: return .one
        case 2, 3: return .twoToThree(count: itemCount)
        case 4, 5, 6: return .fourToSix(count: itemCount)
        default: return .sevenPlus(remaining: max(0, itemCount - 6))
        }
    }
}

public struct ShareCardScore: Equatable, Sendable, Hashable {
    public var valueText: String?
    public var unitText: String?
    public var completionText: String?
    public var annotation: String?

    public init(
        valueText: String? = nil,
        unitText: String? = nil,
        completionText: String? = nil,
        annotation: String? = nil
    ) {
        self.valueText = valueText
        self.unitText = unitText
        self.completionText = completionText
        self.annotation = annotation
    }

    public var isCompletionOnly: Bool { completionText != nil && valueText == nil }
}

public struct ShareCardItem: Equatable, Sendable, Hashable {
    public var name: String
    public var illustration: ShareCardIllustration
    public var score: ShareCardScore
    public var isBreakthrough: Bool

    public init(
        name: String,
        illustration: ShareCardIllustration,
        score: ShareCardScore,
        isBreakthrough: Bool
    ) {
        self.name = name
        self.illustration = illustration
        self.score = score
        self.isBreakthrough = isBreakthrough
    }
}

public struct ShareCardModel: Equatable, Sendable, Hashable {
    public var kind: ShareCardKind
    public var dateLabel: String
    public var title: String
    public var heroIllustration: ShareCardIllustration?
    public var primaryName: String?
    public var primaryScore: ShareCardScore?
    public var items: [ShareCardItem]
    public var overflowCaption: String?
    public var summaryLayout: ShareCardSummaryLayout?
    public var progressCaption: String?
    public var progressValue: String?
    public var streakCaption: String?
    public var planFallbackCaption: String?
    public var encouragement: String
    public var brand: String
    public var showsPBBadge: Bool
    public var pbDeltaCaption: String?
    public var accessibilitySummary: String

    public init(
        kind: ShareCardKind,
        dateLabel: String,
        title: String,
        heroIllustration: ShareCardIllustration? = nil,
        primaryName: String? = nil,
        primaryScore: ShareCardScore? = nil,
        items: [ShareCardItem] = [],
        overflowCaption: String? = nil,
        summaryLayout: ShareCardSummaryLayout? = nil,
        progressCaption: String? = nil,
        progressValue: String? = nil,
        streakCaption: String? = nil,
        planFallbackCaption: String? = nil,
        encouragement: String,
        brand: String = "DaddyCoach",
        showsPBBadge: Bool = false,
        pbDeltaCaption: String? = nil,
        accessibilitySummary: String
    ) {
        self.kind = kind
        self.dateLabel = dateLabel
        self.title = title
        self.heroIllustration = heroIllustration
        self.primaryName = primaryName
        self.primaryScore = primaryScore
        self.items = items
        self.overflowCaption = overflowCaption
        self.summaryLayout = summaryLayout
        self.progressCaption = progressCaption
        self.progressValue = progressValue
        self.streakCaption = streakCaption
        self.planFallbackCaption = planFallbackCaption
        self.encouragement = encouragement
        self.brand = brand
        self.showsPBBadge = showsPBBadge
        self.pbDeltaCaption = pbDeltaCaption
        self.accessibilitySummary = accessibilitySummary
    }
}

public struct ShareCardCatalogType: Equatable, Sendable, Hashable {
    public var id: String
    public var code: String
    public var name: String
    public var category: String
    public var iconKey: String
    public var metricType: String
    public var unit: String?
    public var pbEnabled: Bool
    public var isPreset: Bool
    public var isActive: Bool

    public init(
        id: String,
        code: String,
        name: String,
        category: String,
        iconKey: String,
        metricType: String,
        unit: String?,
        pbEnabled: Bool,
        isPreset: Bool,
        isActive: Bool
    ) {
        self.id = id
        self.code = code
        self.name = name
        self.category = category
        self.iconKey = iconKey
        self.metricType = metricType
        self.unit = unit
        self.pbEnabled = pbEnabled
        self.isPreset = isPreset
        self.isActive = isActive
    }
}

public struct ShareCardRecordSnapshot: Equatable, Sendable, Hashable {
    public var id: String
    public var activityTypeId: String
    public var name: String?
    public var value: Int?
    public var unit: String?
    public var completedAt: String
    public var businessDate: BusinessDate
    public var source: String
    public var isBreakthrough: Bool
    public var version: Int
    public var confirmation: ShareCardConfirmation
    public var isDeleted: Bool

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
        confirmation: ShareCardConfirmation = .confirmed,
        isDeleted: Bool = false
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
        self.confirmation = confirmation
        self.isDeleted = isDeleted
    }
}

public struct ShareCardCheckInSnapshot: Equatable, Sendable, Hashable {
    public var status: String
    public var plannedCount: Int?
    public var completedCount: Int?
    public var streakDays: Int?
    public var serverConfirmed: Bool

    public init(
        status: String,
        plannedCount: Int?,
        completedCount: Int?,
        streakDays: Int?,
        serverConfirmed: Bool
    ) {
        self.status = status
        self.plannedCount = plannedCount
        self.completedCount = completedCount
        self.streakDays = streakDays
        self.serverConfirmed = serverConfirmed
    }
}

public struct ShareCardPlanItemSnapshot: Equatable, Sendable, Hashable {
    public var activityTypeId: String?
    public var code: String
    public var name: String
    public var status: String
    public var source: ShareCardPlanSource

    public init(
        activityTypeId: String? = nil,
        code: String,
        name: String,
        status: String,
        source: ShareCardPlanSource
    ) {
        self.activityTypeId = activityTypeId
        self.code = code
        self.name = name
        self.status = status
        self.source = source
    }
}

public struct ShareCardBreakthroughSnapshot: Equatable, Sendable, Hashable, Codable {
    public var recordId: String?
    public var activityTypeId: String?
    public var unit: String?
    public var previousValue: Int
    public var newValue: Int
    public var delta: Int

    public init(
        recordId: String? = nil,
        activityTypeId: String? = nil,
        unit: String? = nil,
        previousValue: Int,
        newValue: Int,
        delta: Int
    ) {
        self.recordId = recordId
        self.activityTypeId = activityTypeId
        self.unit = unit
        self.previousValue = previousValue
        self.newValue = newValue
        self.delta = delta
    }
}

public struct ShareCardBuildContext: Equatable, Sendable {
    public var today: BusinessDate
    public var catalog: [ShareCardCatalogType]
    public var records: [ShareCardRecordSnapshot]
    public var checkIn: ShareCardCheckInSnapshot?
    public var planItems: [ShareCardPlanItemSnapshot]
    public var breakthroughs: [ShareCardBreakthroughSnapshot]
    public var summaryDataComplete: Bool
    public var pbOutcome: String?

    public init(
        today: BusinessDate,
        catalog: [ShareCardCatalogType],
        records: [ShareCardRecordSnapshot],
        checkIn: ShareCardCheckInSnapshot? = nil,
        planItems: [ShareCardPlanItemSnapshot] = [],
        breakthroughs: [ShareCardBreakthroughSnapshot] = [],
        summaryDataComplete: Bool = true,
        pbOutcome: String? = nil
    ) {
        self.today = today
        self.catalog = catalog
        self.records = records
        self.checkIn = checkIn
        self.planItems = planItems
        self.breakthroughs = breakthroughs
        self.summaryDataComplete = summaryDataComplete
        self.pbOutcome = pbOutcome
    }
}

public enum ShareCardUnavailableReason: String, Equatable, Sendable, Hashable {
    case recordMissing
    case recordDeleted
    case typeInactive
    case typeOutOfScope
    case unsafeName
    case summaryIncomplete
    case summaryEmpty
}

public enum ShareCardBuildResult: Equatable, Sendable {
    case ready(ShareCardModel)
    case unavailable(ShareCardUnavailableReason)
}

public enum ShareCardIntent: Equatable, Sendable, Hashable {
    case single(recordId: String, businessDate: BusinessDate)
    case daily(businessDate: BusinessDate)
}
