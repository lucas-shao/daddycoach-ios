import Domain
import Foundation
import Wire

public struct OutboxMigrationOutcome: Equatable, Sendable {
    public var items: [OutboxItem]
    public var rewrittenIds: [String]
    public var requeuedAuthIds: [String]
    public var heldForReviewIds: [String]
    public var duplicateIds: [String]

    public init(
        items: [OutboxItem],
        rewrittenIds: [String] = [],
        requeuedAuthIds: [String] = [],
        heldForReviewIds: [String] = [],
        duplicateIds: [String] = []
    ) {
        self.items = items
        self.rewrittenIds = rewrittenIds
        self.requeuedAuthIds = requeuedAuthIds
        self.heldForReviewIds = heldForReviewIds
        self.duplicateIds = duplicateIds
    }
}

/// 启动时修复卡死的 outbox：能映射到真实 ULID 的纠正后重试；未认证的重新排队；无法恢复的留在待核对列表。
public enum OutboxStartupMigration {
    public static let duplicateErrorCode = "DUPLICATE_PENDING"
    public static let unresolvedTypeErrorCode = "UNRESOLVED_ACTIVITY_TYPE"

    public static func migrate(
        items: [OutboxItem],
        catalog: [ActivityTypeDTO],
        now: Date = Date()
    ) -> OutboxMigrationOutcome {
        var rewrittenIds: [String] = []
        var requeuedAuthIds: [String] = []
        var heldForReviewIds: [String] = []
        var duplicateIds: [String] = []

        var nextItems = items.map { item -> OutboxItem in
            guard isMutable(item) else { return item }
            var next = item
            let wasUnauthenticated = item.lastErrorCode == "UNAUTHENTICATED"
                || (item.state == .needsReview && item.lastErrorCode == "UNAUTHENTICATED")

            if next.path == "/activity-records", let payload = next.payloadJSON,
               var body = try? JSONDecoder().decode(CreateActivityRecordRequest.self, from: payload) {
                if let serverId = ActivityTypeIdentity.resolvedServerId(raw: body.activityTypeId, catalog: catalog) {
                    if body.activityTypeId != serverId {
                        body.activityTypeId = serverId
                        if let encoded = try? JSONBody.encode(body) {
                            next = next.replacingPayload(encoded, newKey: UUID().uuidString)
                            rewrittenIds.append(next.id)
                        }
                    } else if shouldRequeueAfterCodeRepair(next) {
                        next = requeue(next)
                    }
                } else if next.state != .needsReview {
                    next.state = .needsReview
                    next.lastErrorCode = wasUnauthenticated ? "UNAUTHENTICATED" : unresolvedTypeErrorCode
                    heldForReviewIds.append(next.id)
                } else {
                    if next.lastErrorCode == nil || next.lastErrorCode?.isEmpty == true {
                        next.lastErrorCode = wasUnauthenticated ? "UNAUTHENTICATED" : unresolvedTypeErrorCode
                    }
                    heldForReviewIds.append(next.id)
                }
            }

            if wasUnauthenticated, canSend(next) || next.path != "/activity-records" {
                next = requeue(next)
                requeuedAuthIds.append(next.id)
            } else if wasUnauthenticated {
                next.state = .needsReview
                next.lastErrorCode = "UNAUTHENTICATED"
            }
            return next
        }

        nextItems = markDuplicateActivityRecords(nextItems, catalog: catalog, duplicateIds: &duplicateIds)
        _ = now
        return OutboxMigrationOutcome(
            items: nextItems,
            rewrittenIds: rewrittenIds,
            requeuedAuthIds: requeuedAuthIds,
            heldForReviewIds: heldForReviewIds,
            duplicateIds: duplicateIds
        )
    }

    public static func migrate(
        records: [OutboxRecord],
        catalog: [ActivityTypeDTO],
        now: Date = Date()
    ) -> (records: [OutboxRecord], outcome: OutboxMigrationOutcome) {
        let items = records.compactMap(OutboxRecordMapping.item(from:))
        let outcome = migrate(items: items, catalog: catalog, now: now)
        return (outcome.items.map(OutboxRecordMapping.record(from:)), outcome)
    }

    public static func requeueAfterAuthentication(items: [OutboxItem]) -> [OutboxItem] {
        items.map { item in
            guard isUnauthenticated(item) || (item.state == .needsReview && item.lastErrorCode == "UNAUTHENTICATED") else {
                return item
            }
            return requeue(item)
        }
    }

    /// 活动记录在拿到真实 ULID 之前不得发出。
    public static func canSend(_ item: OutboxItem) -> Bool {
        guard item.path == "/activity-records" else { return true }
        guard let payload = item.payloadJSON,
              let body = try? JSONDecoder().decode(CreateActivityRecordRequest.self, from: payload)
        else { return false }
        return ActivityTypeIdentity.isServerAssignedId(body.activityTypeId)
    }

    private static func isMutable(_ item: OutboxItem) -> Bool {
        switch item.state {
        case .acknowledged, .cancelled, .expired:
            return false
        default:
            return true
        }
    }

    /// 旧 404 条目在 payload 已是 ULID、但失败原因仍是编码 ID 导致的 NOT_FOUND 时，允许再送一次。
    /// 仅当 lastError 仍指向未解析类型时重试；真实 ULID 的 404 留在待核对。
    private static func shouldRequeueAfterCodeRepair(_ item: OutboxItem) -> Bool {
        item.state == .needsReview && item.lastErrorCode == unresolvedTypeErrorCode
    }

    private static func isUnauthenticated(_ item: OutboxItem) -> Bool {
        item.lastErrorCode == "UNAUTHENTICATED" && (item.state == .needsReview || item.state == .queued || item.state == .backoff)
    }

    private static func requeue(_ item: OutboxItem) -> OutboxItem {
        var next = item
        next.state = .queued
        next.attemptCount = 0
        next.nextRetryAt = nil
        if next.lastErrorCode == "UNAUTHENTICATED" || next.lastErrorCode == "NOT_FOUND" || next.lastErrorCode == unresolvedTypeErrorCode {
            next.lastErrorCode = nil
        }
        return next
    }

    private static func markDuplicateActivityRecords(
        _ items: [OutboxItem],
        catalog: [ActivityTypeDTO],
        duplicateIds: inout [String]
    ) -> [OutboxItem] {
        let ordered = items.sorted { lhs, rhs in
            if lhs.sequence != rhs.sequence { return lhs.sequence < rhs.sequence }
            return lhs.originalTime < rhs.originalTime
        }
        var keeperByKey: [String: String] = [:]
        var duplicateSet = Set<String>()
        for item in ordered where item.path == "/activity-records" && isMutable(item) {
            guard let key = duplicateKey(for: item, catalog: catalog) else { continue }
            if keeperByKey[key] == nil {
                keeperByKey[key] = item.id
            } else if keeperByKey[key] != item.id {
                duplicateSet.insert(item.id)
            }
        }
        duplicateIds.append(contentsOf: duplicateSet.sorted())
        return items.map { item in
            guard duplicateSet.contains(item.id) else { return item }
            var next = item
            next.state = .needsReview
            next.lastErrorCode = duplicateErrorCode
            next.nextRetryAt = nil
            return next
        }
    }

    private static func duplicateKey(for item: OutboxItem, catalog: [ActivityTypeDTO]) -> String? {
        guard let payload = item.payloadJSON,
              let body = try? JSONDecoder().decode(CreateActivityRecordRequest.self, from: payload)
        else { return nil }
        let typeId = ActivityTypeIdentity.resolvedServerId(raw: body.activityTypeId, catalog: catalog) ?? body.activityTypeId
        let value = body.value.map(String.init) ?? ""
        return "\(typeId)|\(value)|\(body.completedAt)"
    }
}

public enum OutboxRecordMapping {
    public static func record(from item: OutboxItem) -> OutboxRecord {
        OutboxRecord(
            id: item.id,
            generation: item.generation,
            sequence: item.sequence,
            method: item.method,
            path: item.path,
            payloadJSON: item.payloadJSON,
            mediaRelativePath: item.mediaRelativePath,
            idempotencyKey: item.idempotencyKey,
            dependsOn: item.dependsOn,
            originalTime: item.originalTime,
            attemptCount: item.attemptCount,
            nextRetryAt: item.nextRetryAt,
            state: item.state.rawValue,
            jobId: item.jobId,
            lastErrorCode: item.lastErrorCode,
            uploadedMediaId: item.uploadedMediaId
        )
    }

    public static func item(from record: OutboxRecord) -> OutboxItem? {
        guard let state = OutboxState(rawValue: record.state) else { return nil }
        return OutboxItem(
            id: record.id,
            generation: record.generation,
            sequence: record.sequence,
            method: record.method,
            path: record.path,
            payloadJSON: record.payloadJSON,
            mediaRelativePath: record.mediaRelativePath,
            idempotencyKey: record.idempotencyKey,
            dependsOn: record.dependsOn,
            originalTime: record.originalTime,
            attemptCount: record.attemptCount,
            nextRetryAt: record.nextRetryAt,
            state: state,
            jobId: record.jobId,
            lastErrorCode: record.lastErrorCode,
            uploadedMediaId: record.uploadedMediaId
        )
    }
}
