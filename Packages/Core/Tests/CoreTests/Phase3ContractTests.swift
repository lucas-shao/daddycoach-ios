import Algorithms
import Domain
import Wire
import XCTest

final class Phase3ContractTests: XCTestCase {
    func testRecognitionJSONIsPrimaryAndMultipartRemainsCompatible() throws {
        let meta = RecognitionMeta(
            subject: "math",
            regions: [RecognitionRegionMeta(order: 1, mediaId: "m1", normalizedPath: [[0.1, 0.2]])],
            retryOfJobId: "job-old"
        )
        let jsonEndpoint = try Endpoints.createRecognition(meta)
        XCTAssertEqual(jsonEndpoint.contentType, "application/json")
        XCTAssertEqual(jsonEndpoint.path, "/recognitions")
        let body = String(data: jsonEndpoint.body ?? Data(), encoding: .utf8) ?? ""
        XCTAssertTrue(body.contains("m1"))
        XCTAssertTrue(body.contains("job-old"))

        let multipart = Endpoints.createRecognitionMultipart(metaJSON: try JSONBody.encode(meta))
        XCTAssertTrue((multipart.contentType ?? "").contains("multipart/form-data"))
        let form = String(data: multipart.body ?? Data(), encoding: .utf8) ?? ""
        XCTAssertTrue(form.contains("name=\"meta\""))
    }

    func testJobTypeMathGuideReplacesMathTurnAndTypedResults() throws {
        XCTAssertEqual(JobType.parse("MATH_GUIDE"), .mathGuide)
        XCTAssertTrue(JobType.allCases.map(\.rawValue).contains("MATH_GUIDE"))
        XCTAssertEqual(JobType.allCases.count, 8)

        let ocr = JobResultDecoder.decode(
            jobType: "RECOGNITION_OCR",
            result: .object(["recognitionId": .string("r1")])
        )
        guard case .recognitionOCR(let ocrValue) = ocr else { return XCTFail("ocr") }
        XCTAssertEqual(ocrValue.recognitionId, "r1")

        let guide = JobResultDecoder.decode(
            jobType: "MATH_GUIDE",
            result: .object(["sessionId": .string("s1"), "turnId": .string("t1")])
        )
        guard case .mathGuide(let guideValue) = guide else { return XCTFail("guide") }
        XCTAssertEqual(guideValue.sessionId, "s1")
        XCTAssertEqual(guideValue.turnId, "t1")

        let variants = JobResultDecoder.decode(
            jobType: "VARIANT_GENERATE",
            result: .object(["variantIds": .array([.string("v1"), .string("v2")])])
        )
        guard case .variantGenerate(let variantValue) = variants else { return XCTFail("variants") }
        XCTAssertEqual(variantValue.variantIds, ["v1", "v2"])

        let transcode = JobResultDecoder.decode(
            jobType: "DAD_NOTE_TRANSCODE",
            result: .object([
                "audioKey": .string("a1"),
                "mediaId": .string("a1"),
                "durationSec": .number(12.4),
                "status": .string("ready")
            ])
        )
        guard case .dadNoteTranscode(let transcodeValue) = transcode else { return XCTFail("transcode") }
        XCTAssertEqual(transcodeValue.mediaId, "a1")
    }

    func testHomeIncompleteReasonDecodesVersion() throws {
        let json = """
        {"id":"reason-1","targetItemIds":["p1"],"status":"active","version":4}
        """.data(using: .utf8)!
        let dto = try JSONDecoder().decode(HomeIncompleteReasonDTO.self, from: json)
        XCTAssertEqual(dto.version, 4)
        let patch = CreateIncompleteReasonRequest(
            businessDate: BusinessDate(iso: "2026-12-24")!,
            targetType: "all_remaining",
            targetItemIds: ["p1"],
            voiceMediaId: nil,
            transcript: nil,
            reasonTag: "tired",
            planVersion: 1,
            assignmentVersion: 1,
            overwriteConfirmed: false,
            version: dto.version
        )
        let encoded = String(data: try JSONBody.encode(patch), encoding: .utf8) ?? ""
        XCTAssertTrue(encoded.contains("\"version\":4") || encoded.contains("\"version\": 4"))
    }

    func testDecodeTimeAnomaly422() {
        let json = """
        {"code":"TIME_ANOMALY_CONFIRM_REQUIRED","message":"这条离线记录的时间看起来不太对，请确认后再保存","data":{"confirmToken":"tok-1","timeAnomalyConfirmToken":"tok-1","clientCompletedAt":"2026-12-23T18:46:00+08:00","serverNow":"2026-12-24T09:00:00+08:00","suggestedBusinessDate":"2026-12-23","reason":"CLOCK_TOO_OLD"},"requestId":"r-time"}
        """.data(using: .utf8)!
        XCTAssertThrowsError(try ResponseDecoder.decode(ActivityRecordResponse.self, response: HTTPResponse(statusCode: 422, body: json))) { error in
            guard case APIError.timeAnomalyConfirmRequired(let payload, _, _) = error else {
                return XCTFail("expected time anomaly, got \(error)")
            }
            XCTAssertEqual(payload.resolvedTimeAnomalyToken, "tok-1")
            XCTAssertEqual(payload.reason, "CLOCK_TOO_OLD")
        }
    }

    func testTimeAnomalyStateMachineKeepServerExpireAndNewKey() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let payload = APIErrorPayload(
            confirmToken: "tok-keep",
            clientCompletedAt: "2026-12-23T18:46:00+08:00",
            serverNow: "2026-12-24T09:00:00+08:00",
            suggestedBusinessDate: "2026-12-23",
            reason: "CROSS_DAY_SKEW",
            message: TimeAnomalyPolicy.defaultMessage
        )
        guard let prompt = TimeAnomalyPolicy.prompt(
            from: payload,
            message: TimeAnomalyPolicy.defaultMessage,
            activityTypeId: "rope",
            value: 128,
            originalCompletedAt: "2026-12-23T18:46:00+08:00",
            originalIdempotencyKey: "old-key",
            now: now
        ) else { return XCTFail("prompt") }

        var state = TimeAnomalyPolicy.reduce(state: .idle, event: .receivedConfirmRequired(prompt), now: now)
        XCTAssertEqual(state.phase, .awaitingConfirm)

        state = TimeAnomalyPolicy.reduce(state: state, event: .choose(.keepRecordedTime), now: now)
        XCTAssertEqual(state.phase, .retrying)
        XCTAssertEqual(state.lastChoice, .keepRecordedTime)

        let original = CreateActivityRecordRequest(
            activityTypeId: "rope",
            value: 128,
            completedAt: "2026-12-23T18:46:00+08:00",
            offline: true,
            outlierConfirmToken: nil,
            planItemId: nil
        )
        let keep = TimeAnomalyPolicy.retryRequest(original: original, prompt: prompt, choice: .keepRecordedTime, now: now)
        XCTAssertEqual(keep?.timeAnomalyConfirmToken, "tok-keep")
        XCTAssertEqual(keep?.useServerTime, false)

        let server = TimeAnomalyPolicy.retryRequest(original: original, prompt: prompt, choice: .useServerTime, now: now)
        XCTAssertEqual(server?.useServerTime, true)

        let later = now.addingTimeInterval(TimeAnomalyPolicy.tokenTTL + 1)
        state = TimeAnomalyPolicy.reduce(state: state, event: .expireIfNeeded(now: later), now: later)
        XCTAssertEqual(state.phase, .expired)
        XCTAssertNil(TimeAnomalyPolicy.retryRequest(original: original, prompt: prompt, choice: .keepRecordedTime, now: later))
        XCTAssertEqual(OutboxScheduler.classify(status: 422, code: "TIME_ANOMALY_CONFIRM_REQUIRED", requiresConfirm: nil), .timeAnomalyConfirm)
    }

    func testEnglishScoreHidesWhenUntrustedOrEmpty() {
        let voiced = SignalSummary(durationSec: 3, voicedRatio: 0.8, peakToAverage: 3, noiseFloor: 0.1, decoded: true)
        let untrusted = WordAligner(calibrated: false).align(
            target: "hello",
            samples: [WordSample(text: "hello", start: 0, duration: 0.4, confidence: 0.9)],
            signal: voiced
        )
        let hidden = EnglishScorePolicy.present(alignment: untrusted, onDeviceAvailable: true, recognizedText: "hello")
        XCTAssertFalse(hidden.showsNumericScore)
        XCTAssertNil(hidden.accuracy)
        XCTAssertFalse(hidden.encouragement.contains("0"))

        let empty = EnglishScorePolicy.present(alignment: untrusted, onDeviceAvailable: true, recognizedText: "  ")
        XCTAssertFalse(empty.showsNumericScore)
        XCTAssertNil(empty.accuracy)

        let unavailable = EnglishScorePolicy.present(alignment: untrusted, onDeviceAvailable: false, recognizedText: "hello")
        XCTAssertFalse(unavailable.showsNumericScore)

        let trusted = WordAligner(calibrated: true).align(
            target: "hello",
            samples: [WordSample(text: "hello", start: 0, duration: 0.4, confidence: 0.95)],
            signal: voiced
        )
        let shown = EnglishScorePolicy.present(alignment: trusted, onDeviceAvailable: true, recognizedText: "hello")
        XCTAssertTrue(shown.showsNumericScore)
        XCTAssertEqual(shown.accuracy, 100)
    }

    func testWrongBookDefaultFilterAndSubjectWindow() {
        let today = BusinessDate(iso: "2026-12-24")!
        let recent = MistakeItemDTO(
            id: "1",
            summary: "彩笔",
            tags: ["乘除"],
            difficultyPoint: nil,
            archivedDate: BusinessDate(iso: "2026-12-21")!,
            mastery: "improving",
            correctStreak: 1,
            lastPracticeAt: nil,
            subject: "math",
            imageMediaId: "img-1"
        )
        let old = MistakeItemDTO(
            id: "2",
            summary: "旧题",
            tags: [],
            difficultyPoint: nil,
            archivedDate: BusinessDate(iso: "2026-10-01")!,
            mastery: "review",
            correctStreak: 0,
            lastPracticeAt: nil,
            subject: "math",
            imageMediaId: nil
        )
        let mastered = MistakeItemDTO(
            id: "3",
            summary: "已会",
            tags: [],
            difficultyPoint: nil,
            archivedDate: BusinessDate(iso: "2026-12-20")!,
            mastery: "mastered",
            correctStreak: 2,
            lastPracticeAt: nil,
            subject: "math",
            imageMediaId: nil
        )
        let query = WrongBookQuery(filter: .review, subject: "math", last30DaysOnly: true, today: today)
        let visible = WrongBookPolicy.visibleItems([recent, old, mastered], query: query)
        XCTAssertEqual(visible.map(\.id), ["1"])
        XCTAssertEqual(WrongBookPolicy.defaultMasteryQuery(for: .review), "pending,review,improving")
        XCTAssertTrue(WrongBookPolicy.canDisplayMastered(serverMastery: "mastered"))
        XCTAssertEqual(ChallengePolicy.emptyCopy(state: "no_history"), "今天没有待复习的题")
        XCTAssertTrue(ParentGatePolicy.requiresParentVerification(.family))
        XCTAssertTrue(ParentGatePolicy.nicknameAllowed("安安"))
        XCTAssertFalse(ParentGatePolicy.nicknameAllowed(""))
    }
}
