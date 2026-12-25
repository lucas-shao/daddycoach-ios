import Wire
import XCTest

final class APIBaseURLTests: XCTestCase {
    func testUnsetEnvironmentFallsBackToProductionOnDeviceDebug() {
        XCTAssertEqual(
            APIContract.resolvedBaseURL(environmentValue: nil, isDebug: true, isSimulator: false),
            APIContract.productionBaseURL
        )
        XCTAssertEqual(
            APIContract.resolvedBaseURL(environmentValue: nil, allowOverride: true),
            APIContract.productionBaseURL
        )
        XCTAssertEqual(APIContract.productionBaseURL, "https://daddycoach.me/api/v1")
        XCTAssertEqual(APIContract.localSimulatorBaseURL, "http://127.0.0.1:8080/api/v1")
    }

    func testSimulatorDebugDefaultsToLocalBackendWhenUnsetEmptyOrInvalid() {
        XCTAssertEqual(
            APIContract.resolvedBaseURL(environmentValue: nil, isDebug: true, isSimulator: true),
            APIContract.localSimulatorBaseURL
        )
        XCTAssertEqual(
            APIContract.resolvedBaseURL(environmentValue: "", isDebug: true, isSimulator: true),
            APIContract.localSimulatorBaseURL
        )
        XCTAssertEqual(
            APIContract.resolvedBaseURL(environmentValue: "   ", isDebug: true, isSimulator: true),
            APIContract.localSimulatorBaseURL
        )
        XCTAssertEqual(
            APIContract.resolvedBaseURL(environmentValue: "not-a-url", isDebug: true, isSimulator: true),
            APIContract.localSimulatorBaseURL
        )
        XCTAssertEqual(
            APIContract.resolvedBaseURL(environmentValue: "ftp://127.0.0.1:8080/api/v1", isDebug: true, isSimulator: true),
            APIContract.localSimulatorBaseURL
        )
    }

    func testValidOverrideWinsOnSimulatorAndDeviceDebug() {
        XCTAssertEqual(
            APIContract.resolvedBaseURL(
                environmentValue: "http://127.0.0.1:8080/api/v1",
                isDebug: true,
                isSimulator: true
            ),
            "http://127.0.0.1:8080/api/v1"
        )
        XCTAssertEqual(
            APIContract.resolvedBaseURL(
                environmentValue: "https://daddycoach.me/api/v1",
                isDebug: true,
                isSimulator: true
            ),
            APIContract.productionBaseURL
        )
        XCTAssertEqual(
            APIContract.resolvedBaseURL(
                environmentValue: "http://192.168.1.20:8080/api/v1",
                isDebug: true,
                isSimulator: true
            ),
            "http://192.168.1.20:8080/api/v1"
        )
        XCTAssertEqual(
            APIContract.resolvedBaseURL(
                environmentValue: "http://127.0.0.1:8080/api/v1",
                allowOverride: true
            ),
            "http://127.0.0.1:8080/api/v1"
        )
        XCTAssertEqual(
            APIContract.resolvedBaseURL(
                environmentValue: "https://localhost:8443/api/v1",
                allowOverride: true
            ),
            "https://localhost:8443/api/v1"
        )
    }

    func testWhitespaceAndTrailingSlashAreNormalized() {
        XCTAssertEqual(
            APIContract.resolvedBaseURL(
                environmentValue: "  http://127.0.0.1:8080/api/v1/  ",
                allowOverride: true
            ),
            "http://127.0.0.1:8080/api/v1"
        )
        XCTAssertEqual(
            APIContract.resolvedBaseURL(
                environmentValue: "http://127.0.0.1:8080/api/v1///",
                isDebug: true,
                isSimulator: true
            ),
            "http://127.0.0.1:8080/api/v1"
        )
    }

    func testInvalidValuesFallBackToProductionOnDeviceDebug() {
        let invalid = [
            "",
            "   ",
            "not-a-url",
            "ftp://127.0.0.1:8080/api/v1",
            "http://",
            "http:///api/v1",
            "/api/v1",
            "http://127.0.0.1:8080/api/v1?x=1",
            "javascript:alert(1)"
        ]
        for value in invalid {
            XCTAssertEqual(
                APIContract.resolvedBaseURL(environmentValue: value, allowOverride: true),
                APIContract.productionBaseURL,
                "expected fallback for \(value)"
            )
        }
    }

    func testReleaseModeIgnoresOverrideAndSimulatorFlag() {
        XCTAssertEqual(
            APIContract.resolvedBaseURL(
                environmentValue: "http://127.0.0.1:8080/api/v1",
                allowOverride: false
            ),
            APIContract.productionBaseURL
        )
        XCTAssertEqual(
            APIContract.resolvedBaseURL(
                environmentValue: "  https://localhost:8443/api/v1/  ",
                allowOverride: false
            ),
            APIContract.productionBaseURL
        )
        XCTAssertEqual(
            APIContract.resolvedBaseURL(
                environmentValue: nil,
                isDebug: false,
                isSimulator: true
            ),
            APIContract.productionBaseURL
        )
        XCTAssertEqual(
            APIContract.resolvedBaseURL(
                environmentValue: "http://127.0.0.1:8080/api/v1",
                isDebug: false,
                isSimulator: true
            ),
            APIContract.productionBaseURL
        )
        XCTAssertEqual(
            APIContract.resolvedBaseURL(
                environmentValue: nil,
                isDebug: false,
                isSimulator: false
            ),
            APIContract.productionBaseURL
        )
    }

    func testDebugBuildReadsProcessDefaultWhenUnset() {
        #if DEBUG
        #if targetEnvironment(simulator)
        let isSimulator = true
        #else
        let isSimulator = false
        #endif
        XCTAssertEqual(
            APIContract.baseURL,
            APIContract.resolvedBaseURL(
                environmentValue: ProcessInfo.processInfo.environment[APIContract.debugBaseURLEnvironmentKey],
                isDebug: true,
                isSimulator: isSimulator
            )
        )
        #else
        XCTAssertEqual(APIContract.baseURL, APIContract.productionBaseURL)
        #endif
        XCTAssertEqual(APIContract.baseURLValue.absoluteString, APIContract.baseURL)
    }

    func testResolveMediaURLKeepsAbsoluteAndJoinsRelativeToBase() {
        let absolute = APIContract.resolveMediaURL("https://cdn.example/clip.m4a")
        XCTAssertEqual(absolute?.absoluteString, "https://cdn.example/clip.m4a")

        let relative = APIContract.resolveMediaURL("/media/clip.m4a")
        XCTAssertEqual(relative?.host, APIContract.baseURLValue.host)
        XCTAssertEqual(relative?.path, "/media/clip.m4a")
        XCTAssertNil(APIContract.resolveMediaURL("   "))
    }
}
