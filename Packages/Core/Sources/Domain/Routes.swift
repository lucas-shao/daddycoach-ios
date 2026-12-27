import Foundation

/// 类型化路由。覆盖 5 张核心屏与 15 张入口落点，保证入口可跳转。
public enum AppRoute: Hashable, Sendable, Codable {
    case pairing
    case home
    case weeklyPlan
    case activityTypeManage
    case growthCalendar
    case growthCalendarDate(date: String)
    case growthDailyDetail(date: String)
    case activityHistory
    case personalBest
    case personalBestHistory(activityTypeId: String)
    case wrongBook
    case wrongBookDetail(id: String)
    case settings
    case pendingSync
    case recordPicker
    case recordActivity(activityTypeId: String, planItemId: String?, source: RecordSource)
    case recordActivityEdit(recordId: String)
    case mathEntry
    case mathTutor(sessionId: String)
    case mathPractice(variantId: String, challengeId: String?)
    case englishEntry
    case englishPractice(sessionId: String)
    case capture(subject: CaptureSubject)
    case dailyChallenge
    case dailyChallengeItem(id: String)
    case incompleteReason(scope: IncompleteScope)
    case celebration(eventId: String)
    case checkInCelebration
    case deviceCapabilityProbe
}

public enum RecordSource: String, Hashable, Sendable, Codable {
    case plan
    case extra
    case optional
}

public enum CaptureSubject: String, Hashable, Sendable, Codable {
    case math
    case english
}

public enum IncompleteScope: Hashable, Sendable, Codable {
    case allRemaining
    case single(planItemId: String)
}

public enum OverlayRoute: Hashable, Sendable {
    case incompleteReason(IncompleteScope)
    case homeRecordEdit(recordId: String)
    case celebration(eventId: String)
    case checkInCelebration
    case mathSwitchConfirm
    case parentVerification
    case timeAnomalyConfirm
}

public enum DeepLinkIntent: Hashable, Sendable {
    case todayPending
}

public enum HomeEntry: String, CaseIterable, Sendable {
    case weeklyPlan
    case growthTop
    case growthBottom
    case settings
    case pianoRow
    case englishStart
    case englishBottom
    case optionalStart
    case swap
    case challenge
    case incomplete
    case incompleteSuccess
    case mathBottom
    case recordBottom

    public var destination: AppRoute {
        switch self {
        case .weeklyPlan: return .weeklyPlan
        case .growthTop, .growthBottom: return .growthCalendar
        case .settings: return .settings
        case .pianoRow: return .recordActivity(activityTypeId: "piano", planItemId: nil, source: .plan)
        case .englishStart, .englishBottom: return .englishEntry
        case .optionalStart: return .recordActivity(activityTypeId: "dance", planItemId: nil, source: .optional)
        case .swap, .incompleteSuccess: return .home
        case .challenge: return .dailyChallenge
        case .incomplete: return .incompleteReason(scope: .allRemaining)
        case .mathBottom: return .mathEntry
        case .recordBottom: return .recordPicker
        }
    }

    public var resolvedDestination: AppRoute {
        LearningRouteGuard.resolvedHomeEntry(self)
    }
}
