import Algorithms
import Domain
import XCTest

final class OutboxSchedulerTests: XCTestCase {
    func testTwoPhasePrefersMediaUploadBeforeBusiness() {
        let now = Date()
        let upload = OutboxItem(
            id: "up",
            generation: 1,
            sequence: 2,
            method: "POST",
            path: "/incomplete-reasons/voices",
            mediaRelativePath: "Media/a.m4a",
            originalTime: now,
            state: .queued
        )
        var business = OutboxItem(
            id: "biz",
            generation: 1,
            sequence: 1,
            method: "POST",
            path: "/incomplete-reasons",
            originalTime: now,
            state: .queued
        )
        business.dependsOn = "up"
        XCTAssertEqual(OutboxScheduler.nextSendable(items: [business, upload], now: now)?.id, "up")

        var uploaded = upload
        uploaded.state = .acknowledged
        uploaded.uploadedMediaId = "media-1"
        XCTAssertEqual(OutboxScheduler.nextSendable(items: [business, uploaded], now: now)?.id, "biz")
        XCTAssertTrue(OutboxScheduler.dependenciesSatisfied(business, among: [business, uploaded]))
    }

    func testConflict409And422NeedReview() {
        XCTAssertEqual(OutboxScheduler.classify(status: 409, code: "VERSION_CONFLICT", requiresConfirm: nil), .needsReview)
        XCTAssertEqual(OutboxScheduler.classify(status: 422, code: "VALIDATION_FAILED", requiresConfirm: nil), .needsReview)
        XCTAssertEqual(OutboxScheduler.classify(status: 409, code: "STATE_CONFLICT", requiresConfirm: true), .mathSwitchConfirm)
        XCTAssertEqual(OutboxScheduler.classify(status: 503, code: "SERVICE_UNAVAILABLE", requiresConfirm: nil), .retryable)
        XCTAssertEqual(OutboxScheduler.classify(status: 400, code: "BAD_REQUEST", requiresConfirm: nil), .stopNoRetry)
        XCTAssertEqual(OutboxScheduler.classify(status: 404, code: "NOT_FOUND", requiresConfirm: nil), .needsReview)
        XCTAssertEqual(OutboxScheduler.presentation(status: 409, code: "VERSION_CONFLICT").code, "VERSION_CONFLICT")
        XCTAssertEqual(OutboxScheduler.presentation(status: 422, code: "OUTLIER_CONFIRM_REQUIRED").title, "这个成绩和平时差得比较多")
    }

    func testMutexBlocksSameDayOptionalWrites() {
        let now = Date()
        var sending = OutboxItem(
            id: "a",
            generation: 1,
            sequence: 1,
            method: "POST",
            path: "/daily-optional-assignments/1/swap",
            originalTime: now,
            state: .sending
        )
        let queued = OutboxItem(
            id: "b",
            generation: 1,
            sequence: 2,
            method: "POST",
            path: "/daily-optional-assignments/1/start",
            originalTime: now,
            state: .queued
        )
        XCTAssertTrue(OutboxScheduler.isBlockedByMutex(queued, inflight: [sending]))
        sending.state = .acknowledged
        XCTAssertFalse(OutboxScheduler.isBlockedByMutex(queued, inflight: [sending]))
    }

    func testBindUploadedMediaIdIntoBusinessPayload() {
        let payload = Data("{\"reasonTag\":\"tired\"}".utf8)
        let bound = OutboxScheduler.bindUploadedMedia(payload: payload, field: "voiceMediaId", mediaId: "m-9")
        let json = String(data: bound ?? Data(), encoding: .utf8) ?? ""
        XCTAssertTrue(json.contains("m-9"))
        XCTAssertEqual(OutboxScheduler.mediaField(forBusinessPath: "/incomplete-reasons"), "voiceMediaId")
    }

    func testMemoryStoreRoundTripKeepsIdempotencyKey() throws {
        let store = MemoryOutboxStore()
        let record = OutboxRecord(
            id: "1",
            generation: 1,
            sequence: 1,
            method: "POST",
            path: "/activity-records",
            payloadJSON: Data("{}".utf8),
            mediaRelativePath: nil,
            idempotencyKey: "stable-key",
            dependsOn: nil,
            originalTime: Date(),
            attemptCount: 0,
            nextRetryAt: nil,
            state: "queued",
            jobId: nil,
            lastErrorCode: nil,
            uploadedMediaId: nil
        )
        try store.upsert(record)
        XCTAssertEqual(try store.loadAll().first?.idempotencyKey, "stable-key")
    }
}
