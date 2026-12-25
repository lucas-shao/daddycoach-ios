import Algorithms
import Domain
import Foundation
import Wire
import XCTest

final class PairingErrorPolicyTests: XCTestCase {
    func testDecodeBind409PreservesStatusCodeAndMessage() {
        let json = """
        {"code":"DEVICE_ALREADY_BOUND","message":"已经有一台有效学习设备，请先撤销旧设备","data":null,"requestId":"bind-409"}
        """.data(using: .utf8)!
        XCTAssertThrowsError(
            try ResponseDecoder.decode(BindDeviceResponse.self, response: HTTPResponse(statusCode: 409, body: json))
        ) { error in
            guard case APIError.http(let status, let code, let message, _, let requestId) = error else {
                return XCTFail("expected http error, got \(error)")
            }
            XCTAssertEqual(status, 409)
            XCTAssertEqual(code, "DEVICE_ALREADY_BOUND")
            XCTAssertEqual(message, "已经有一台有效学习设备，请先撤销旧设备")
            XCTAssertEqual(requestId, "bind-409")
            XCTAssertEqual(
                PairingErrorPolicy.userMessage(for: error),
                PairingErrorPolicy.deviceAlreadyBound
            )
        }
    }

    func testDecodeBind409KeepsCodeWhenRequestIdMissingAndDataMismatched() {
        let json = """
        {"code":"DEVICE_ALREADY_BOUND","message":"已经有一台有效学习设备，请先撤销旧设备","data":"unexpected"}
        """.data(using: .utf8)!
        XCTAssertThrowsError(
            try ResponseDecoder.decode(BindDeviceResponse.self, response: HTTPResponse(statusCode: 409, body: json))
        ) { error in
            guard case APIError.http(let status, let code, let message, _, _) = error else {
                return XCTFail("expected http error, got \(error)")
            }
            XCTAssertEqual(status, 409)
            XCTAssertEqual(code, "DEVICE_ALREADY_BOUND")
            XCTAssertEqual(message, "已经有一台有效学习设备，请先撤销旧设备")
        }
    }

    func testDeviceAlreadyBoundGuidesDadToRevokeOldDevice() {
        let error = APIError.http(
            status: 409,
            code: "DEVICE_ALREADY_BOUND",
            message: "已经有一台有效学习设备，请先撤销旧设备",
            payload: nil,
            requestId: "r-bind"
        )
        XCTAssertEqual(
            PairingErrorPolicy.userMessage(for: error),
            "已经有一台有效学习设备，请先在爸爸端撤销旧设备后再配对"
        )
    }

    func testDeviceAlreadyBoundUsesFinerDadRevokeMessageWhenPresent() {
        let finer = "已经有一台有效学习设备，请先在爸爸端撤销旧设备后再配对"
        XCTAssertEqual(
            PairingErrorPolicy.userMessage(status: 409, code: "DEVICE_ALREADY_BOUND", message: finer),
            finer
        )
    }

    func testUnauthenticatedAndInvalidPairingCodesKeepClearCopy() {
        XCTAssertEqual(
            PairingErrorPolicy.userMessage(for: APIError.unauthenticated),
            PairingErrorPolicy.invalidOrExpiredCode
        )
        XCTAssertEqual(
            PairingErrorPolicy.userMessage(status: 401, code: "UNAUTHENTICATED", message: "unauthorized"),
            PairingErrorPolicy.invalidOrExpiredCode
        )
        XCTAssertEqual(
            PairingErrorPolicy.userMessage(status: 400, code: "PAIRING_CODE_EXPIRED", message: "expired"),
            PairingErrorPolicy.invalidOrExpiredCode
        )
        XCTAssertEqual(
            PairingErrorPolicy.userMessage(status: 400, code: "PAIRING_CODE_INVALID", message: ""),
            PairingErrorPolicy.invalidOrExpiredCode
        )
    }

    func testDecode401StillMapsToUnauthenticatedPairingCopy() {
        let json = """
        {"code":"UNAUTHENTICATED","message":"配对码无效或已过期","requestId":"bind-401"}
        """.data(using: .utf8)!
        XCTAssertThrowsError(
            try ResponseDecoder.decode(BindDeviceResponse.self, response: HTTPResponse(statusCode: 401, body: json))
        ) { error in
            guard case APIError.unauthenticated = error else {
                return XCTFail("expected unauthenticated, got \(error)")
            }
            XCTAssertEqual(
                PairingErrorPolicy.userMessage(for: error),
                "配对码无效或已过期，请向爸爸要一个新的"
            )
        }
    }

    func testRateLimitDoesNotLookLikeNetworkFailure() {
        let withChinese = PairingErrorPolicy.userMessage(
            status: 429,
            code: "RATE_LIMITED",
            message: "尝试次数太多，请两分钟后再试"
        )
        XCTAssertEqual(withChinese, "尝试次数太多，请两分钟后再试")
        XCTAssertFalse(withChinese.contains("连不上"))

        let withoutMessage = PairingErrorPolicy.userMessage(status: 429, code: "RATE_LIMITED", message: "")
        XCTAssertEqual(withoutMessage, PairingErrorPolicy.rateLimited)
        XCTAssertFalse(withoutMessage.contains("网络"))
    }

    func testBadRequestUsesChineseServerMessageOrFriendlyFallback() {
        XCTAssertEqual(
            PairingErrorPolicy.userMessage(status: 400, code: "VALIDATION_ERROR", message: "配对码必须是 6 位数字"),
            "配对码必须是 6 位数字"
        )
        XCTAssertEqual(
            PairingErrorPolicy.userMessage(status: 400, code: "VALIDATION_ERROR", message: "Bad Request"),
            PairingErrorPolicy.invalidRequest
        )
        XCTAssertEqual(
            PairingErrorPolicy.userMessage(status: 400, code: "VALIDATION_ERROR", message: "  "),
            PairingErrorPolicy.invalidRequest
        )
    }

    func testOther4xxBusinessErrorsSurfaceServerMessage() {
        XCTAssertEqual(
            PairingErrorPolicy.userMessage(status: 403, code: "FORBIDDEN", message: "这个家庭暂时不能再配对新设备"),
            "这个家庭暂时不能再配对新设备"
        )
        XCTAssertEqual(
            PairingErrorPolicy.userMessage(status: 404, code: "NOT_FOUND", message: ""),
            PairingErrorPolicy.genericFailure
        )
    }

    func testServerErrorsStayDistinctFromNetworkCopy() {
        XCTAssertEqual(
            PairingErrorPolicy.userMessage(status: 503, code: "UNAVAILABLE", message: "配对服务维护中，请十分钟后再试"),
            "配对服务维护中，请十分钟后再试"
        )
        XCTAssertEqual(
            PairingErrorPolicy.userMessage(status: 500, code: "INTERNAL", message: "Internal Server Error"),
            PairingErrorPolicy.serverUnavailable
        )
        XCTAssertEqual(
            PairingErrorPolicy.userMessage(
                for: APIError.http(status: 502, code: "UNKNOWN", message: "请求失败", payload: nil, requestId: nil)
            ),
            PairingErrorPolicy.serverUnavailable
        )
        XCTAssertEqual(
            PairingErrorPolicy.userMessage(status: 500, code: "INTERNAL", message: ""),
            PairingErrorPolicy.serverUnavailable
        )
        XCTAssertFalse(PairingErrorPolicy.serverUnavailable.contains("网络"))
    }

    func testTransportAndURLErrorKeepNetworkFallback() {
        XCTAssertEqual(
            PairingErrorPolicy.userMessage(for: APIError.transport("timed out")),
            PairingErrorPolicy.networkUnavailable
        )
        XCTAssertEqual(
            PairingErrorPolicy.userMessage(for: URLError(.notConnectedToInternet)),
            PairingErrorPolicy.networkUnavailable
        )
        XCTAssertEqual(
            PairingErrorPolicy.userMessage(for: URLError(.timedOut)),
            PairingErrorPolicy.networkUnavailable
        )
        XCTAssertEqual(
            PairingErrorPolicy.userMessage(for: URLError(.cannotConnectToHost)),
            PairingErrorPolicy.networkUnavailable
        )
        XCTAssertEqual(
            PairingErrorPolicy.networkUnavailable,
            "现在连不上，配对码还留着，请检查网络后再试"
        )
    }

    func testDecodingFailureIsNotReportedAsNetworkError() {
        let copy = PairingErrorPolicy.userMessage(for: APIError.decoding("bind"))
        XCTAssertEqual(copy, PairingErrorPolicy.unreadableResponse)
        XCTAssertFalse(copy.contains("网络"))
    }
}
