import XCTest
@testable import AppleClient

final class DesignTokenTests: XCTestCase {
    func testTouchTargetsMeetChildFriendlyMinimum() {
        XCTAssertGreaterThanOrEqual(DesignTokens.Touch.minimum, 48)
        XCTAssertGreaterThanOrEqual(DesignTokens.Touch.primaryHeight, 56)
        XCTAssertEqual(DesignTokens.Radius.card, 24)
        XCTAssertEqual(DesignTokens.Space.landscapeMargin, 44)
    }
}
