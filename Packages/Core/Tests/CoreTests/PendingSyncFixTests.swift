import Algorithms
import Domain
import Wire
import XCTest

final class PendingSyncFixTests: XCTestCase {
    private let pianoULID = "01MAPT0GG2457TXX9QGJP6JS26"
    private let danceULID = "01MAPT0GG2457TXX9QGJP6JS27"
    private let ropeULID = "01MAPT0GG2457TXX9QGJP6JS28"
    private let jugglingULID = "01MAPT0GG2457TXX9QGJP6JS29"

    func testPresetFallbackDoesNotUseCodeAsSubmitId() {
        let fallback = ActivityTypeIdentity.fallbackPresets(cachedCatalog: [])
        XCTAssertEqual(fallback.map(\.code), ["piano", "dance", "rope", "juggling", "english_daily", "reading"])
        XCTAssertTrue(fallback.allSatisfy { $0.id.isEmpty })
        XCTAssertNil(ActivityTypeIdentity.resolvedServerId(raw: "piano", catalog: fallback))
        XCTAssertFalse(ActivityTypeIdentity.canSubmit(raw: "piano", catalog: fallback))
        XCTAssertNil(
            ActivityRecordSubmitPolicy.resolvedRequest(
                activityTypeId: "piano",
                value: 20,
                completedAt: "2026-12-26T09:03:40+08:00",
                offline: false,
                outlierConfirmToken: nil,
                planItemId: nil,
                catalog: fallback
            )
        )
    }

    func testCachedCatalogLetsPresetFallbackSubmitRealULID() {
        let cached = [
            type(id: pianoULID, code: "piano", name: "钢琴"),
            type(id: danceULID, code: "dance", name: "舞蹈"),
            type(id: ropeULID, code: "rope", name: "跳绳"),
            type(id: jugglingULID, code: "juggling", name: "颠球")
        ]
        let fallback = ActivityTypeIdentity.fallbackPresets(cachedCatalog: cached)
        XCTAssertEqual(ActivityTypeIdentity.resolvedServerId(raw: "piano", catalog: fallback), pianoULID)
        XCTAssertEqual(ActivityTypeIdentity.resolvedServerId(raw: pianoULID, catalog: fallback), pianoULID)
        let request = ActivityRecordSubmitPolicy.resolvedRequest(
            activityTypeId: "rope",
            value: 20,
            completedAt: "2026-12-26T09:04:06+08:00",
            offline: false,
            outlierConfirmToken: nil,
            planItemId: nil,
            catalog: fallback
        )
        XCTAssertEqual(request?.activityTypeId, ropeULID)
        XCTAssertNotEqual(request?.activityTypeId, "rope")
    }

    func testNotFoundAndOtherClientErrorsAreNotRetryable() {
        XCTAssertEqual(OutboxScheduler.classify(status: 404, code: "NOT_FOUND", requiresConfirm: nil), .needsReview)
        XCTAssertEqual(OutboxScheduler.classify(status: 405, code: "METHOD_NOT_ALLOWED", requiresConfirm: nil), .needsReview)
        XCTAssertEqual(OutboxScheduler.classify(status: 400, code: "BAD_REQUEST", requiresConfirm: nil), .stopNoRetry)
        XCTAssertEqual(OutboxScheduler.classify(status: 503, code: "SERVICE_UNAVAILABLE", requiresConfirm: nil), .retryable)
        XCTAssertEqual(OutboxScheduler.classify(status: 408, code: "TIMEOUT", requiresConfirm: nil), .retryable)
        XCTAssertEqual(OutboxScheduler.classify(status: 429, code: "RATE_LIMITED", requiresConfirm: nil), .retryable)

        var item = OutboxItem(
            generation: 1,
            sequence: 1,
            method: "POST",
            path: "/activity-records",
            originalTime: Date(),
            state: .sending
        )
        item = OutboxStateMachine.reduce(item: item, event: .conflictOrValidation(code: "NOT_FOUND"), now: Date())
        XCTAssertEqual(item.state, .needsReview)
        XCTAssertFalse(OutboxStateMachine.isReadyToSend(item, now: Date().addingTimeInterval(120)))
    }

    func testSubmitFailureDoesNotAllowDuplicateOfflineCopy() {
        XCTAssertFalse(ActivityRecordSubmitPolicy.allowsDuplicateOfflineCopyAfterFailure)
    }

    func testStartupMigrationRewritesPresetCodesAndRequeues() throws {
        let catalog = [
            type(id: pianoULID, code: "piano", name: "钢琴"),
            type(id: danceULID, code: "dance", name: "舞蹈"),
            type(id: ropeULID, code: "rope", name: "跳绳"),
            type(id: jugglingULID, code: "juggling", name: "颠球")
        ]
        let stuck = try activityItem(
            id: "old-404",
            codeOrId: "piano",
            value: 20,
            completedAt: "2026-12-26T09:03:40+08:00",
            offline: false,
            state: .needsReview,
            attemptCount: 5,
            lastErrorCode: "NOT_FOUND"
        )
        let outcome = OutboxStartupMigration.migrate(items: [stuck], catalog: catalog)
        let migrated = try XCTUnwrap(outcome.items.first)
        let body = try JSONDecoder().decode(CreateActivityRecordRequest.self, from: XCTUnwrap(migrated.payloadJSON))
        XCTAssertEqual(body.activityTypeId, pianoULID)
        XCTAssertEqual(migrated.state, .queued)
        XCTAssertEqual(outcome.rewrittenIds, ["old-404"])
        XCTAssertTrue(OutboxStartupMigration.canSend(migrated))
        XCTAssertNotEqual(migrated.idempotencyKey, stuck.idempotencyKey)
    }

    func testStartupMigrationKeepsUnrecoverableItemsForDiscard() throws {
        let stuck = try activityItem(
            id: "no-catalog",
            codeOrId: "dance",
            value: 50,
            completedAt: "2026-12-26T09:03:59+08:00",
            offline: true,
            state: .needsReview,
            attemptCount: 5,
            lastErrorCode: "NOT_FOUND"
        )
        let outcome = OutboxStartupMigration.migrate(items: [stuck], catalog: [])
        let kept = try XCTUnwrap(outcome.items.first)
        XCTAssertEqual(kept.state, .needsReview)
        XCTAssertEqual(outcome.items.count, 1)
        XCTAssertEqual(PendingOutboxPolicy.pendingCount(items: outcome.items), 1)
        XCTAssertFalse(OutboxStartupMigration.canSend(kept))
    }

    func testUnauthenticatedNeedsReviewRequeuesAfterLogin() throws {
        let stuck = try activityItem(
            id: "unauth",
            codeOrId: pianoULID,
            value: 20,
            completedAt: "2026-12-26T09:03:40+08:00",
            offline: false,
            state: .needsReview,
            attemptCount: 0,
            lastErrorCode: "UNAUTHENTICATED"
        )
        var sending = stuck
        sending.state = .sending
        sending = OutboxStateMachine.reduce(item: sending, event: .authenticationRequired, now: Date())
        XCTAssertEqual(sending.state, .queued)
        XCTAssertEqual(sending.lastErrorCode, "UNAUTHENTICATED")

        let recovered = OutboxStartupMigration.requeueAfterAuthentication(items: [stuck])
        XCTAssertEqual(recovered.first?.state, .queued)
        XCTAssertNil(recovered.first?.lastErrorCode)

        let migrated = OutboxStartupMigration.migrate(
            items: [stuck],
            catalog: [type(id: pianoULID, code: "piano", name: "钢琴")]
        )
        XCTAssertEqual(migrated.items.first?.state, .queued)
        XCTAssertEqual(migrated.requeuedAuthIds, ["unauth"])
    }

    func testDuplicateOfflineCopyStaysReviewableWithoutDeleting() throws {
        let catalog = [type(id: pianoULID, code: "piano", name: "钢琴")]
        let first = try activityItem(
            id: "online",
            sequence: 1,
            codeOrId: "piano",
            value: 20,
            completedAt: "2026-12-26T09:03:40+08:00",
            offline: false,
            state: .needsReview,
            attemptCount: 0,
            lastErrorCode: "UNAUTHENTICATED"
        )
        let second = try activityItem(
            id: "offline-copy",
            sequence: 2,
            codeOrId: "piano",
            value: 20,
            completedAt: "2026-12-26T09:03:40+08:00",
            offline: true,
            state: .needsReview,
            attemptCount: 0,
            lastErrorCode: "UNAUTHENTICATED"
        )
        let outcome = OutboxStartupMigration.migrate(items: [first, second], catalog: catalog)
        XCTAssertEqual(outcome.items.count, 2)
        let keeper = try XCTUnwrap(outcome.items.first(where: { $0.id == "online" }))
        let duplicate = try XCTUnwrap(outcome.items.first(where: { $0.id == "offline-copy" }))
        XCTAssertEqual(keeper.state, .queued)
        XCTAssertEqual(duplicate.state, .needsReview)
        XCTAssertEqual(duplicate.lastErrorCode, OutboxStartupMigration.duplicateErrorCode)
        XCTAssertEqual(PendingOutboxPolicy.pendingCount(items: outcome.items), 2)
    }

    func testDiscardDropsBannerCountWithoutTouchingAcknowledged() throws {
        let pending = try activityItem(
            id: "review",
            codeOrId: "rope",
            value: 20,
            completedAt: "2026-12-26T09:04:06+08:00",
            offline: false,
            state: .needsReview,
            attemptCount: 5,
            lastErrorCode: "NOT_FOUND"
        )
        var acknowledged = pending
        acknowledged.id = "acked"
        acknowledged.state = .acknowledged
        let before = [pending, acknowledged]
        XCTAssertEqual(PendingOutboxPolicy.pendingCount(items: before), 1)

        let discarded = PendingOutboxPolicy.discard(pending)
        XCTAssertEqual(discarded.state, .cancelled)
        let after = [discarded, acknowledged]
        XCTAssertEqual(PendingOutboxPolicy.pendingCount(items: after), 0)
        XCTAssertEqual(after.count, 2)
        XCTAssertEqual(after.first(where: { $0.id == "acked" })?.state, .acknowledged)
    }

    func testCodePayloadIsNotSendableUntilRewritten() throws {
        let item = try activityItem(
            id: "code-payload",
            codeOrId: "juggling",
            value: 12,
            completedAt: "2026-12-26T09:04:12+08:00",
            offline: false,
            state: .queued,
            attemptCount: 0,
            lastErrorCode: nil
        )
        XCTAssertFalse(OutboxStartupMigration.canSend(item))
        XCTAssertNil(OutboxScheduler.nextSendable(items: [item], now: Date()))
    }

    private func type(id: String, code: String, name: String) -> ActivityTypeDTO {
        ActivityTypeDTO(
            id: id,
            code: code,
            name: name,
            category: "interest",
            iconKey: code,
            metricType: "count",
            unit: "个",
            pbEnabled: true,
            softLimit: 100,
            hardLimit: 1000,
            isPreset: true,
            isActive: true,
            version: 1
        )
    }

    private func activityItem(
        id: String,
        sequence: Int = 1,
        codeOrId: String,
        value: Int,
        completedAt: String,
        offline: Bool,
        state: OutboxState,
        attemptCount: Int,
        lastErrorCode: String?
    ) throws -> OutboxItem {
        let body = CreateActivityRecordRequest(
            activityTypeId: codeOrId,
            value: value,
            completedAt: completedAt,
            offline: offline,
            outlierConfirmToken: nil,
            planItemId: nil
        )
        return OutboxItem(
            id: id,
            generation: 1,
            sequence: sequence,
            method: "POST",
            path: "/activity-records",
            payloadJSON: try JSONBody.encode(body),
            originalTime: Date(timeIntervalSince1970: 1_735_178_220),
            attemptCount: attemptCount,
            state: state,
            lastErrorCode: lastErrorCode
        )
    }
}
