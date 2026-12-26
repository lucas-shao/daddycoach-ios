import XCTest

final class DaddyCoachUITests: XCTestCase {
    func testLaunchShowsPairingOrHome() {
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 5))
    }

    func testMuteTogglePersistsAcrossRelaunch() {
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 5))
        openSoundSettings(app)

        let toggle = app.switches["settings.mute.toggle"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 5), "静音开关应带 settings.mute.toggle")
        XCTAssertEqual(toggle.value as? String, "0")

        toggle.tap()
        XCTAssertTrue(waitForSwitch(toggle, value: "1"))

        app.terminate()
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 5))
        openSoundSettings(app)
        let restored = app.switches["settings.mute.toggle"]
        XCTAssertTrue(restored.waitForExistence(timeout: 5))
        XCTAssertEqual(restored.value as? String, "1")

        restored.tap()
        XCTAssertTrue(waitForSwitch(restored, value: "0"))
    }

    private func openSoundSettings(_ app: XCUIApplication) {
        let settings = app.buttons["home.settings"]
        if settings.waitForExistence(timeout: 4) {
            settings.tap()
        } else if app.buttons["设置"].waitForExistence(timeout: 2) {
            app.buttons["设置"].tap()
        }
        let sound = app.buttons["settings.sound.tab"]
        if sound.waitForExistence(timeout: 4) {
            sound.tap()
        } else if app.buttons["声音与播放"].waitForExistence(timeout: 2) {
            app.buttons["声音与播放"].tap()
        }
    }

    private func waitForSwitch(_ toggle: XCUIElement, value: String) -> Bool {
        let predicate = NSPredicate(format: "value == %@", value)
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: toggle)
        return XCTWaiter().wait(for: [expectation], timeout: 3) == .completed
    }
}
