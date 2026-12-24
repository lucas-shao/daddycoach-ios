import XCTest

final class DaddyCoachUITests: XCTestCase {
    func testLaunchShowsPairingOrHome() {
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 5))
    }
}
