import Domain
import Foundation
import Wire

public struct PendingOutboxRow: Hashable, Sendable, Identifiable {
    public var id: String
    public var title: String
    public var detail: String
    public var state: String
    public var lastErrorCode: String?
    public var canDiscard: Bool
    public var needsReview: Bool

    public init(
        id: String,
        title: String,
        detail: String,
        state: String,
        lastErrorCode: String?,
        canDiscard: Bool,
        needsReview: Bool
    ) {
        self.id = id
        self.title = title
        self.detail = detail
        self.state = state
        self.lastErrorCode = lastErrorCode
        self.canDiscard = canDiscard
        self.needsReview = needsReview
    }
}

public enum PendingOutboxPolicy {
    public static let reviewTitle = "待核对的记录"
    public static let discardTitle = "丢掉这条"
    public static let discardConfirm = "丢掉后这条不会再同步，已经记到云端的成绩不受影响。"
    public static let emptyCopy = "没有待同步的记录"
    public static let unauthenticatedHint = "登录状态失效了，重新配对后会继续同步"
    public static let unresolvedTypeHint = "项目编号还不完整，先留着，核对后再丢掉或等目录刷新"
    public static let duplicateHint = "同一次提交留下了重复副本，可以丢掉多余的一条"

    /// 横幅只统计仍可能同步或待用户处理的条目。已确认、已丢弃、已过期不计入。
    public static func isPending(state: String) -> Bool {
        switch state {
        case OutboxState.acknowledged.rawValue, OutboxState.cancelled.rawValue, OutboxState.expired.rawValue:
            return false
        default:
            return true
        }
    }

    public static func pendingCount(_ records: [OutboxRecord]) -> Int {
        records.filter { isPending(state: $0.state) }.count
    }

    public static func pendingCount(items: [OutboxItem]) -> Int {
        items.filter { isPending(state: $0.state.rawValue) }.count
    }

    public static func reviewable(_ records: [OutboxRecord]) -> [OutboxRecord] {
        records
            .filter { isPending(state: $0.state) }
            .sorted { lhs, rhs in
                if lhs.sequence != rhs.sequence { return lhs.sequence < rhs.sequence }
                return lhs.originalTime < rhs.originalTime
            }
    }

    public static func discard(_ record: OutboxRecord) -> OutboxRecord {
        var next = record
        if isPending(state: record.state) {
            next.state = OutboxState.cancelled.rawValue
        }
        return next
    }

    public static func discard(_ item: OutboxItem) -> OutboxItem {
        OutboxStateMachine.reduce(item: item, event: .cancel, now: item.originalTime)
    }

    public static func rows(from records: [OutboxRecord], catalog: [ActivityTypeDTO] = []) -> [PendingOutboxRow] {
        reviewable(records).map { record in
            row(from: record, catalog: catalog)
        }
    }

    public static func row(from record: OutboxRecord, catalog: [ActivityTypeDTO] = []) -> PendingOutboxRow {
        let decoded = decodeActivity(record.payloadJSON)
        let typeName = displayName(for: decoded?.activityTypeId, catalog: catalog)
        let valueText: String
        if let value = decoded?.value {
            valueText = "\(value)"
        } else {
            valueText = ""
        }
        let title: String
        if record.path == "/activity-records" {
            title = valueText.isEmpty ? typeName : "\(typeName) \(valueText)"
        } else {
            title = record.path
        }
        var detailParts: [String] = []
        if record.state == OutboxState.needsReview.rawValue {
            detailParts.append("需要核对")
        } else {
            detailParts.append("等待同步")
        }
        if let code = record.lastErrorCode, !code.isEmpty {
            detailParts.append(code)
        }
        if record.lastErrorCode == "UNAUTHENTICATED" {
            detailParts.append(unauthenticatedHint)
        }
        if record.lastErrorCode == OutboxStartupMigration.duplicateErrorCode {
            detailParts.append(duplicateHint)
        }
        if let rawId = decoded?.activityTypeId, ActivityTypeIdentity.resolvedServerId(raw: rawId, catalog: catalog) == nil {
            detailParts.append(unresolvedTypeHint)
        }
        if decoded?.offline == true {
            detailParts.append("离线副本")
        }
        return PendingOutboxRow(
            id: record.id,
            title: title,
            detail: detailParts.joined(separator: " · "),
            state: record.state,
            lastErrorCode: record.lastErrorCode,
            canDiscard: isPending(state: record.state),
            needsReview: record.state == OutboxState.needsReview.rawValue
        )
    }

    private static func displayName(for rawId: String?, catalog: [ActivityTypeDTO]) -> String {
        guard let rawId, !rawId.isEmpty else { return "兴趣运动" }
        if let match = ActivityTypeIdentity.catalogEntry(matching: rawId, in: catalog) {
            return match.name
        }
        switch rawId {
        case "piano": return "钢琴"
        case "dance": return "舞蹈"
        case "rope": return "跳绳"
        case "juggling": return "颠球"
        default: return "兴趣运动"
        }
    }

    private static func decodeActivity(_ payload: Data?) -> CreateActivityRecordRequest? {
        guard let payload else { return nil }
        return try? JSONDecoder().decode(CreateActivityRecordRequest.self, from: payload)
    }
}
