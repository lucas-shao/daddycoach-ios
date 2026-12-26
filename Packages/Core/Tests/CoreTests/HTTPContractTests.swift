import Domain
import Wire
import XCTest

final class HTTPContractTests: XCTestCase {
    func testBindHasNoBearerAndWriteHasIdempotencyKey() throws {
        let endpoint = try Endpoints.bind(BindDeviceRequest(pairingCode: "483920", deviceId: "install", deviceName: "iPad"))
        let request = RequestFactory.make(endpoint: endpoint, deviceToken: "secret", idempotencyKey: "key-1")
        XCTAssertNil(request.headers["Authorization"])
        XCTAssertEqual(request.headers["Idempotency-Key"], "key-1")
        XCTAssertEqual(request.headers["X-Client-Request-Id"], "key-1")
    }

    func testDeviceRequestUsesBearer() {
        let request = RequestFactory.make(endpoint: Endpoints.home(date: nil), deviceToken: "tok", idempotencyKey: nil)
        XCTAssertEqual(request.headers["Authorization"], "Bearer tok")
        XCTAssertNil(request.headers["Idempotency-Key"])
    }

    func testPatchFamilySettingsAddsParentHeader() throws {
        let endpoint = try Endpoints.patchFamilySettings(
            PatchFamilySettingsRequest(version: 3, nickname: "新昵称"),
            parentToken: "parent-short"
        )
        let request = RequestFactory.make(endpoint: endpoint, deviceToken: "tok", idempotencyKey: "k")
        XCTAssertEqual(request.headers["X-Parent-Verification"], "parent-short")
        XCTAssertEqual(request.headers["Authorization"], "Bearer tok")
    }

    func testPlaybackEndpoint() {
        let endpoint = Endpoints.mediaPlayback(id: "01JMEDIA")
        XCTAssertEqual(endpoint.method, "POST")
        XCTAssertEqual(endpoint.path, "/media/01JMEDIA/playback")
    }

    func testDecodeMathSwitch409RequiresConfirm() {
        let json = """
        {"code":"STATE_CONFLICT","message":"要换一道新题吗？刚才这道题会自动帮你保存","data":{"requiresConfirm":true},"requestId":"r1"}
        """.data(using: .utf8)!
        let response = HTTPResponse(statusCode: 409, body: json)
        XCTAssertThrowsError(try ResponseDecoder.decode(MathSessionResponse.self, response: response)) { error in
            guard case APIError.mathSwitchRequiresConfirm = error else {
                return XCTFail("expected requiresConfirm, got \(error)")
            }
        }
    }

    func testDecodeSuccessHomeAndHiddenTranscript() throws {
        let json = """
        {
          "code":"OK","message":"ok","requestId":"r2",
          "data":{
            "businessDate":"2026-12-23",
            "greeting":{"date":"2026-12-23","greetingText":"放学啦","quoteText":"春眠不觉晓","quoteAuthor":"孟浩然","funnyTwist":"闹钟就能睡觉觉了","source":"FALLBACK_BANK"},
            "dadNote":{"id":"n1","targetDate":"2026-12-23","contentType":"TEXT_VOICE","content":"今天慢慢来","hasAudio":true,"audioMediaId":"m1","durationSec":5,"transcriptAvailable":false,"transcript":null,"readAt":null,"playedAt":null,"version":1},
            "plan":{"state":"planned","mandatory":[{"planItemId":"p1","activityTypeId":"a1","code":"piano","name":"钢琴","status":"completed","explained":false,"completedLater":false}],"optional":[]},
            "checkIn":{"status":"partial","plannedCount":3,"completedCount":1,"checkedInAt":null,"streakDays":4,"version":1},
            "optionalAssignment":null,
            "incompleteReasons":[],
            "challenge":{"available":true,"total":2,"completed":1},
            "resume":null
          }
        }
        """.data(using: .utf8)!
        let delivery = try ResponseDecoder.decode(HomeDTO.self, response: HTTPResponse(statusCode: 200, body: json))
        guard case .finished(let home) = delivery else { return XCTFail("expected finished") }
        XCTAssertEqual(home.plan.mandatory.first?.name, "钢琴")
        XCTAssertEqual(home.plan.resolvedItems.map(\.name), ["钢琴"])
        XCTAssertTrue(home.plan.isLegacyPayload)
        XCTAssertEqual(home.dadNote?.showsTranscript, false)
    }

    func testDecodeAcceptedJob() throws {
        let json = """
        {"code":"OK","message":"ok","requestId":"r3","data":{"jobId":"j1","status":"queued","pollAfterMs":1000}}
        """.data(using: .utf8)!
        let delivery = try ResponseDecoder.decode(MathSessionResponse.self, response: HTTPResponse(statusCode: 202, body: json))
        guard case .accepted(let ticket) = delivery else { return XCTFail("expected accepted") }
        XCTAssertEqual(ticket.jobId, "j1")
    }

    func testMissingIdempotencyKeyRejected() async {
        let client = DefaultAPIClient(transport: StubTransport(), tokenProvider: { "tok" })
        do {
            _ = try await client.send(Endpoints.health(), idempotencyKey: nil)
            XCTFail("GET should succeed")
        } catch {
            // health is GET without auth; stub returns failure body, ignore
        }
        do {
            let endpoint = try Endpoints.createIncompleteReason(
                CreateIncompleteReasonRequest(
                    businessDate: BusinessDate(iso: "2026-12-24")!,
                    targetType: "all_remaining",
                    targetItemIds: ["p1"],
                    voiceMediaId: nil,
                    transcript: nil,
                    reasonTag: "tired",
                    planVersion: 1,
                    assignmentVersion: 1,
                    overwriteConfirmed: false
                )
            )
            _ = try await client.send(endpoint, idempotencyKey: nil)
            XCTFail("write without key must fail")
        } catch APIError.missingIdempotencyKey {
            // expected
        } catch {
            XCTFail("unexpected \(error)")
        }
    }
}

private struct StubTransport: HTTPTransport {
    func send(_ request: HTTPRequest) async throws -> HTTPResponse {
        HTTPResponse(statusCode: 500, body: Data("{}".utf8))
    }
}
