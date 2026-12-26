import XCTest

final class DaddyCoachUITests: XCTestCase {
    func testLaunchShowsPairingOrHome() {
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 5))
    }

    func testWeeklyPlanSaveStayKeepsPageWeekAndDay() {
        let app = launchFixture("weekly-plan-save")
        openWeeklyPlan(app)
        let day = app.buttons["周三  12.30"]
        XCTAssertTrue(day.waitForExistence(timeout: 6))
        day.tap()
        app.buttons["安排好啦"].tap()
        let toast = app.staticTexts["周计划已保存"]
        XCTAssertTrue(toast.waitForExistence(timeout: 6))
        XCTAssertTrue(app.staticTexts["我的周计划"].exists)
        XCTAssertTrue(day.exists)
        XCTAssertFalse(app.buttons["home.weeklyPlan"].exists)
        sleep(3)
        XCTAssertTrue(app.staticTexts["我的周计划"].exists)
        XCTAssertTrue(day.exists)
        app.buttons["安排好啦"].tap()
        XCTAssertTrue(toast.waitForExistence(timeout: 6))
        XCTAssertTrue(app.staticTexts["我的周计划"].exists)
        app.buttons["返回"].tap()
        XCTAssertTrue(app.buttons["home.weeklyPlan"].waitForExistence(timeout: 4))
    }

    func testWeeklyPlanSaveFailureKeepsDraftWithoutSuccessToast() {
        let app = launchFixture("weekly-plan-save-failure")
        openWeeklyPlan(app)
        XCTAssertTrue(app.buttons["英语"].waitForExistence(timeout: 6))
        app.buttons["安排好啦"].tap()
        XCTAssertFalse(app.staticTexts["周计划已保存"].waitForExistence(timeout: 2))
        XCTAssertTrue(app.staticTexts["我的周计划"].exists)
        XCTAssertTrue(app.buttons["英语"].exists)
    }

    func testDelayedRecordCallbackDoesNotPopWeeklyPlan() {
        let app = launchFixture("delayed-record-pop")
        XCTAssertTrue(app.staticTexts["英语"].waitForExistence(timeout: 6))
        app.staticTexts["英语"].tap()
        let record = app.buttons["记好啦"]
        XCTAssertTrue(record.waitForExistence(timeout: 4))
        record.tap()
        if app.navigationBars.buttons.element(boundBy: 0).waitForExistence(timeout: 2) {
            app.navigationBars.buttons.element(boundBy: 0).tap()
        }
        openWeeklyPlan(app)
        XCTAssertTrue(app.staticTexts["我的周计划"].waitForExistence(timeout: 4))
        sleep(5)
        XCTAssertTrue(app.staticTexts["我的周计划"].exists)
        XCTAssertFalse(app.buttons["home.weeklyPlan"].exists)
    }

    func testMuteTogglePersistsAcrossRelaunch() {
        let app = launchFixture("weekly-plan-save")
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

    private func launchFixture(_ scenario: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["DADDYCOACH_UI_TEST"] = scenario
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 5))
        return app
    }

    private func openWeeklyPlan(_ app: XCUIApplication) {
        let entry = app.buttons["home.weeklyPlan"]
        XCTAssertTrue(entry.waitForExistence(timeout: 6))
        entry.tap()
        XCTAssertTrue(app.staticTexts["我的周计划"].waitForExistence(timeout: 6))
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
