import Wire
import XCTest

final class APIBaseURLTests: XCTestCase {
    func testUnsetEnvironmentFallsBackToProduction() {
        XCTAssertEqual(
            APIContract.resolvedBaseURL(environmentValue: nil, allowOverride: true),
            APIContract.productionBaseURL
        )
        XCTAssertEqual(APIContract.productionBaseURL, "https://daddycoach.me/api/v1")
    }

    func testValidLocalHTTPURLOverridesWhenAllowed() {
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
                allowOverride: true
            ),
            "http://127.0.0.1:8080/api/v1"
        )
    }

    func testInvalidValuesFallBackToProduction() {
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

    func testReleaseModeIgnoresOverride() {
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
    }

    func testDebugBuildReadsProcessDefaultWhenUnset() {
        #if DEBUG
        XCTAssertEqual(
            APIContract.baseURL,
            APIContract.resolvedBaseURL(
                environmentValue: ProcessInfo.processInfo.environment[APIContract.debugBaseURLEnvironmentKey],
                allowOverride: true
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
