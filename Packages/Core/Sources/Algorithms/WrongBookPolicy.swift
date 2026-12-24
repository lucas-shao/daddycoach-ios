import Domain
import Foundation
import Wire

public enum WrongBookFilter: String, Sendable, Hashable, CaseIterable {
    case all
    case review
    case improving
    case mastered
    case pending
}

public struct WrongBookQuery: Sendable, Hashable {
    public var filter: WrongBookFilter
    public var subject: String?
    public var last30DaysOnly: Bool
    public var today: BusinessDate

    public init(filter: WrongBookFilter = .review, subject: String? = nil, last30DaysOnly: Bool = true, today: BusinessDate) {
        self.filter = filter
        self.subject = subject
        self.last30DaysOnly = last30DaysOnly
        self.today = today
    }
}

public enum WrongBookPolicy {
    /// 设计稿默认：全部 / 待巩固 / 巩固中 / 已攻克；落地默认近 30 天待练习、待巩固、巩固中。
    public static func defaultMasteryQuery(for filter: WrongBookFilter) -> String? {
        switch filter {
        case .all: return nil
        case .review: return "pending,review,improving"
        case .improving: return "improving"
        case .mastered: return "mastered"
        case .pending: return "pending"
        }
    }

    public static func matches(_ item: MistakeItemDTO, query: WrongBookQuery) -> Bool {
        if let subject = query.subject, !subject.isEmpty {
            let itemSubject = (item.subject ?? "math").lowercased()
            if itemSubject != subject.lowercased() { return false }
        }
        if query.last30DaysOnly {
            let earliest = BusinessCalendar.addingDays(-30, to: query.today)
            if item.archivedDate < earliest { return false }
        }
        switch query.filter {
        case .all:
            return true
        case .review:
            return ["pending", "review", "improving"].contains(item.mastery)
        case .improving:
            return item.mastery == "improving"
        case .mastered:
            return item.mastery == "mastered"
        case .pending:
            return item.mastery == "pending" || item.mastery == "review"
        }
    }

    public static func visibleItems(_ items: [MistakeItemDTO], query: WrongBookQuery) -> [MistakeItemDTO] {
        items.filter { matches($0, query: query) }
            .sorted { lhs, rhs in
                if lhs.archivedDate != rhs.archivedDate { return lhs.archivedDate > rhs.archivedDate }
                return lhs.id < rhs.id
            }
    }

    public static func masteredCollapsed(_ items: [MistakeItemDTO]) -> [MistakeItemDTO] {
        items.filter { $0.mastery == "mastered" }
    }

    public static func progressLabel(mastery: String, streak: Int) -> String {
        let status = MasteryStatus(rawValue: mastery)?.label ?? mastery
        if mastery == MasteryStatus.mastered.rawValue {
            return "已攻克"
        }
        return "\(status) \(min(max(streak, 0), 2))/2"
    }

    /// 客户端不得把 mastered 当作权威结果提交；掌握度只展示服务端回写。
    public static func canDisplayMastered(serverMastery: String) -> Bool {
        serverMastery == MasteryStatus.mastered.rawValue
    }
}
