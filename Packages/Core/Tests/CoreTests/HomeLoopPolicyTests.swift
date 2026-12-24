import Algorithms
import Domain
import Wire
import XCTest

final class HomeLoopPolicyTests: XCTestCase {
    func testCelebrationOnlyOnBreakthrough() {
        XCTAssertTrue(ActivityRecordPolicy.shouldCelebrate(pbOutcome: "breakthrough"))
        XCTAssertFalse(ActivityRecordPolicy.shouldCelebrate(pbOutcome: "baseline"))
        XCTAssertFalse(ActivityRecordPolicy.shouldCelebrate(pbOutcome: "tied"))
        XCTAssertFalse(ActivityRecordPolicy.shouldCelebrate(pbOutcome: "normal"))
        XCTAssertNil(ActivityRecordPolicy.validate(metricType: "minutes", value: 25))
        XCTAssertNotNil(ActivityRecordPolicy.validate(metricType: "count", value: 0))
        XCTAssertNotNil(ActivityRecordPolicy.validate(metricType: "minutes", value: 2000))
        XCTAssertTrue(ActivityRecordPolicy.isSoftOutlier(metricType: "count", code: "rope", value: 1001, softLimit: nil))
    }

    func testIncompleteReasonRequiresVoiceOrTagAndB4Copy() {
        XCTAssertFalse(IncompleteReasonPolicy.canSubmit(voiceMediaId: nil, localVoicePath: nil, reasonTag: nil, transcript: nil))
        XCTAssertTrue(IncompleteReasonPolicy.canSubmit(voiceMediaId: nil, localVoicePath: nil, reasonTag: "tired", transcript: nil))
        XCTAssertTrue(IncompleteReasonPolicy.canSubmit(voiceMediaId: nil, localVoicePath: "Media/a.m4a", reasonTag: nil, transcript: nil))
        XCTAssertTrue(IncompleteReasonPolicy.durationAllowed(30))
        XCTAssertFalse(IncompleteReasonPolicy.durationAllowed(31))
        XCTAssertEqual(IncompleteReasonPolicy.successCopy(serverMessage: nil), "谢谢你告诉爸爸，今天辛苦啦，先休息一下吧")
        XCTAssertEqual(IncompleteReasonPolicy.successCopy(serverMessage: "  "), ProductCopy.incompleteReasonSuccess)
    }

    func testSwapHiddenWhenStartedCompletedExplainedOrUsed() {
        var snapshot = OptionalSwapSnapshot(
            assignmentId: "a",
            planItemId: "p",
            name: "舞蹈",
            started: false,
            completed: false,
            explained: false,
            canSwap: true,
            swapUsed: false,
            swapRemaining: 1,
            locked: false,
            version: 1
        )
        XCTAssertTrue(OptionalSwapPolicy.canSwap(snapshot))
        snapshot.started = true
        XCTAssertFalse(OptionalSwapPolicy.canSwap(snapshot))
        snapshot.started = false
        snapshot.explained = true
        XCTAssertFalse(OptionalSwapPolicy.canSwap(snapshot))
        snapshot.explained = false
        snapshot.swapUsed = true
        XCTAssertFalse(OptionalSwapPolicy.canSwap(snapshot))
    }

    func testMultipartAndUploadEndpointsCarryAuthReadyBody() throws {
        let endpoint = Endpoints.uploadMedia(purpose: "RECOGNITION_CROP", file: Data("jpeg".utf8), filename: "crop.jpg", mimeType: "image/jpeg")
        XCTAssertEqual(endpoint.path, "/media/uploads")
        XCTAssertTrue(endpoint.contentType?.contains("multipart/form-data") == true)
        let body = String(data: endpoint.body ?? Data(), encoding: .utf8) ?? ""
        XCTAssertTrue(body.contains("RECOGNITION_CROP"))
        XCTAssertTrue(body.contains("crop.jpg"))

        let voice = Endpoints.uploadIncompleteVoice(file: Data("aac".utf8))
        XCTAssertEqual(voice.path, "/incomplete-reasons/voices")
        let request = RequestFactory.make(endpoint: voice, deviceToken: "tok", idempotencyKey: "k1")
        XCTAssertEqual(request.headers["Authorization"], "Bearer tok")
        XCTAssertEqual(request.headers["Idempotency-Key"], "k1")
        XCTAssertTrue(request.headers["Content-Type"]?.contains("multipart/form-data") == true)
    }

    func testPlaybackExpirySkew() {
        let now = Date(timeIntervalSince1970: 1_000)
        XCTAssertTrue(PlaybackCachePolicy.isFresh(expiresAt: now.addingTimeInterval(60), now: now))
        XCTAssertFalse(PlaybackCachePolicy.isFresh(expiresAt: now.addingTimeInterval(5), now: now))
    }
}
