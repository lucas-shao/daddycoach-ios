import Algorithms
import Domain
import XCTest

final class OutboxTests: XCTestCase {
    func testRetryKeepsIdempotencyKey() {
        var item = OutboxItem(
            generation: 1,
            sequence: 1,
            method: "POST",
            path: "/activity-records",
            originalTime: Date(timeIntervalSince1970: 0),
            state: .queued
        )
        let key = item.idempotencyKey
        item = OutboxStateMachine.reduce(item: item, event: .beginSend, now: Date())
        item = OutboxStateMachine.reduce(item: item, event: .networkFailure, now: Date(), jitter: 0)
        XCTAssertEqual(item.state, .backoff)
        XCTAssertEqual(OutboxStateMachine.keyForRetry(item), key)
        XCTAssertEqual(item.idempotencyKey, key)
    }

    func testPayloadChangeRotatesKey() {
        let item = OutboxItem(
            generation: 1,
            sequence: 1,
            method: "POST",
            path: "/activity-records",
            payloadJSON: Data("{\"value\":1}".utf8),
            originalTime: Date()
        )
        let next = item.replacingPayload(Data("{\"value\":2}".utf8), newKey: "new-key")
        XCTAssertEqual(next.idempotencyKey, "new-key")
        XCTAssertNotEqual(next.idempotencyKey, item.idempotencyKey)
    }

    func testBackoffCapsAtSixtyAndHonorsRetryAfter() {
        XCTAssertEqual(BackoffPolicy.delay(attempt: 1, jitter: 0), 1)
        XCTAssertEqual(BackoffPolicy.delay(attempt: 2, jitter: 0), 2)
        XCTAssertEqual(BackoffPolicy.delay(attempt: 3, jitter: 0), 4)
        XCTAssertEqual(BackoffPolicy.delay(attempt: 10, jitter: 0), 60)
        XCTAssertEqual(BackoffPolicy.delay(attempt: 1, jitter: 0, retryAfter: 12), 12)
    }

    func testFiveFailuresNeedReview() {
        var item = OutboxItem(
            generation: 1,
            sequence: 1,
            method: "POST",
            path: "/home",
            originalTime: Date(),
            state: .sending
        )
        let now = Date()
        for _ in 0..<5 {
            item.state = .sending
            item = OutboxStateMachine.reduce(item: item, event: .networkFailure, now: now, jitter: 0)
        }
        XCTAssertEqual(item.state, .needsReview)
    }

    func testCrashGoesUnknownThenSameKey() {
        var item = OutboxItem(
            generation: 1,
            sequence: 1,
            method: "PUT",
            path: "/weekly-plans/2026-12-28",
            originalTime: Date(),
            state: .sending
        )
        let key = item.idempotencyKey
        item = OutboxStateMachine.reduce(item: item, event: .timeoutOrCrash, now: Date())
        XCTAssertEqual(item.state, .unknown)
        XCTAssertTrue(OutboxStateMachine.isReadyToSend(item, now: Date()))
        XCTAssertEqual(item.idempotencyKey, key)
    }

    func testAcceptedMovesToWaitingJob() {
        var item = OutboxItem(
            generation: 1,
            sequence: 1,
            method: "POST",
            path: "/recognitions",
            originalTime: Date(),
            state: .sending
        )
        item = OutboxStateMachine.reduce(item: item, event: .accepted(jobId: "job-9"), now: Date())
        XCTAssertEqual(item.state, .waitingJob)
        XCTAssertEqual(item.jobId, "job-9")
        item = OutboxStateMachine.reduce(item: item, event: .jobSucceeded, now: Date())
        XCTAssertEqual(item.state, .acknowledged)
    }

    func testMediaTwoPhaseKeysAreIndependent() {
        var pipeline = MediaUploadPipeline(uploadKey: "up-1", businessKey: "biz-1")
        XCTAssertFalse(pipeline.canBindBusiness)
        pipeline.markUploaded(mediaId: "media-1")
        XCTAssertTrue(pipeline.canBindBusiness)
        XCTAssertEqual(pipeline.uploadKey, "up-1")
        XCTAssertEqual(pipeline.businessKey, "biz-1")
        pipeline.markBound()
        XCTAssertEqual(pipeline.stage, .bound)
    }
}
