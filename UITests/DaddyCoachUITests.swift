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
        let goEnglish = app.buttons["home.goRecord.英语"].firstMatch
        XCTAssertTrue(goEnglish.waitForExistence(timeout: 6) || app.staticTexts["英语"].waitForExistence(timeout: 2))
        if goEnglish.exists {
            goEnglish.tap()
        } else {
            app.staticTexts["英语"].tap()
        }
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

    func testHomeV6LayoutHidesSettingsBottomBarAndLegacyPlanCopy() {
        let app = launchFixture("home-v6")
        XCTAssertTrue(app.staticTexts["今日打卡"].waitForExistence(timeout: 6))
        XCTAssertTrue(app.buttons["home.weeklyPlan"].exists || app.buttons["我的周计划"].exists)
        XCTAssertTrue(app.buttons["home.growth"].exists || app.buttons["成长记录"].exists)
        XCTAssertFalse(app.buttons["home.settings"].exists)
        XCTAssertFalse(app.buttons["设置"].exists)
        XCTAssertFalse(app.buttons["记一下"].exists)
        XCTAssertFalse(app.staticTexts["必打卡"].exists)
        XCTAssertFalse(app.staticTexts["今日选择"].exists)
        XCTAssertFalse(app.staticTexts["播放留言"].exists)
        XCTAssertTrue(app.staticTexts["额外加练"].exists)
        XCTAssertTrue(app.buttons["home.extraPractice"].exists || app.buttons["额外加练，记录计划外的活动"].exists)
        XCTAssertTrue(app.staticTexts["英语"].exists)
        XCTAssertTrue(app.buttons["home.goRecord.阅读"].exists)
        XCTAssertTrue(app.buttons["home.edit.英语"].exists)
        XCTAssertTrue(app.staticTexts["本周坚持"].exists)
        XCTAssertTrue(app.staticTexts["今天没来得及完成？写句原因告诉爸爸"].exists)
        XCTAssertTrue(app.staticTexts["不错不错，昨天跳绳和钢琴都很认真，今天也继续加油呀！"].exists)
        XCTAssertFalse(app.staticTexts["0/0"].exists)
    }

    func testHomeInlineEditOpensSheetForSingleRecordAndExpandsMergedRows() {
        let app = launchFixture("home-edit")
        XCTAssertTrue(app.buttons["home.edit.英语"].waitForExistence(timeout: 6))
        app.buttons["home.edit.英语"].tap()
        XCTAssertTrue(
            app.buttons["home.count.英语"].waitForExistence(timeout: 4)
                || app.buttons["今天记了 2 次，展开查看"].waitForExistence(timeout: 1)
                || app.staticTexts["今日 2 次"].waitForExistence(timeout: 1)
        )
        let subEdit = app.buttons["home.edit.sub.r-en"].exists
            ? app.buttons["home.edit.sub.r-en"]
            : app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "的英语记录")).firstMatch
        XCTAssertTrue(subEdit.waitForExistence(timeout: 4))
        subEdit.tap()
        XCTAssertTrue(app.staticTexts["修改今日记录 · 英语"].waitForExistence(timeout: 4))
        XCTAssertTrue(app.textFields["home.recordEdit.value"].exists || app.textFields["这次的成绩"].exists)
        app.buttons["取消"].tap()

        XCTAssertTrue(app.buttons["home.edit.钢琴"].waitForExistence(timeout: 4))
        app.buttons["home.edit.钢琴"].tap()
        XCTAssertTrue(app.staticTexts["修改今日记录 · 钢琴"].waitForExistence(timeout: 4))
        let field = app.textFields["home.recordEdit.value"].exists ? app.textFields["home.recordEdit.value"] : app.textFields["这次的成绩"]
        XCTAssertTrue(field.waitForExistence(timeout: 3))
        field.tap()
        field.clearAndType("30")
        XCTAssertTrue(app.buttons["保存修改"].exists)
        app.buttons["保存修改"].tap()
        XCTAssertTrue(app.staticTexts["已改好啦"].waitForExistence(timeout: 4) || app.staticTexts["30 分钟"].waitForExistence(timeout: 4))
        XCTAssertFalse(app.staticTexts["生成打卡图"].exists)
    }

    func testHomeIncompleteReasonFreeTextAndEcho() {
        let app = launchFixture("home-reason")
        XCTAssertTrue(app.staticTexts["已告诉爸爸：今天下课晚了"].waitForExistence(timeout: 6))
        app.buttons["修改未完成原因"].tap()
        XCTAssertTrue(app.staticTexts["告诉爸爸今天的情况"].waitForExistence(timeout: 4))
        let field = app.textFields["reason.transcript"]
        XCTAssertTrue(field.waitForExistence(timeout: 3))
        field.tap()
        field.clearAndType("今天去同学家玩了")
        app.buttons["告诉爸爸"].tap()
        XCTAssertTrue(app.staticTexts["谢谢你告诉爸爸，今天辛苦啦，先休息一下吧"].waitForExistence(timeout: 5) || app.staticTexts["已告诉爸爸：今天去同学家玩了"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["已完成 0/2 项"].exists)
        XCTAssertFalse(app.buttons["发送给爸爸"].exists)

        let withdraw = app.buttons["home.incompleteReason.withdraw"]
        XCTAssertTrue(withdraw.waitForExistence(timeout: 5) || app.buttons["撤回今天的未完成说明"].waitForExistence(timeout: 1))
        (withdraw.exists ? withdraw : app.buttons["撤回今天的未完成说明"]).tap()
        XCTAssertTrue(app.staticTexts["今天没来得及完成？写句原因告诉爸爸"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["已告诉爸爸：今天去同学家玩了"].exists)
        XCTAssertTrue(app.buttons["home.incompleteReason"].waitForExistence(timeout: 3) || app.staticTexts["写一句 ›"].exists)
    }

    func testHomeIncompleteReasonSubmitHidesEntryAndWithdrawRestoresIt() {
        let app = launchFixture("home-reason-submit")
        let entryCopy = "今天没来得及完成？写句原因告诉爸爸"
        XCTAssertTrue(app.staticTexts[entryCopy].waitForExistence(timeout: 6))
        XCTAssertFalse(app.staticTexts["已告诉爸爸：今天去同学家玩了"].exists)

        let entryButton = app.buttons[entryCopy]
        XCTAssertTrue(entryButton.waitForExistence(timeout: 3) || app.staticTexts[entryCopy].exists)
        if entryButton.exists {
            entryButton.tap()
        } else {
            app.staticTexts[entryCopy].tap()
        }
        XCTAssertTrue(app.staticTexts["告诉爸爸今天的情况"].waitForExistence(timeout: 4))
        let chip = app.buttons["今天去同学家玩了"]
        XCTAssertTrue(chip.waitForExistence(timeout: 3))
        chip.tap()
        app.buttons["告诉爸爸"].tap()

        XCTAssertTrue(
            app.staticTexts["谢谢你告诉爸爸，今天辛苦啦，先休息一下吧"].waitForExistence(timeout: 5)
                || app.staticTexts["已告诉爸爸：今天去同学家玩了"].waitForExistence(timeout: 5)
        )
        XCTAssertTrue(app.staticTexts["已告诉爸爸：今天去同学家玩了"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts[entryCopy].exists)
        XCTAssertFalse(app.buttons[entryCopy].exists)
        XCTAssertTrue(app.buttons["修改未完成原因"].exists || app.buttons["修改"].exists)
        XCTAssertTrue(app.buttons["home.incompleteReason.withdraw"].exists || app.buttons["撤回今天的未完成说明"].exists || app.buttons["撤回"].exists)

        let withdraw = app.buttons["home.incompleteReason.withdraw"]
        if withdraw.exists {
            withdraw.tap()
        } else if app.buttons["撤回今天的未完成说明"].exists {
            app.buttons["撤回今天的未完成说明"].tap()
        } else {
            app.buttons["撤回"].tap()
        }
        XCTAssertTrue(app.staticTexts[entryCopy].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["已告诉爸爸：今天去同学家玩了"].exists)
    }

    func testMuteTogglePersistsAcrossRelaunch() {
        let app = launchFixture("settings-mute")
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
        let identified = app.buttons["home.weeklyPlan"]
        if identified.waitForExistence(timeout: 6) {
            identified.tap()
        } else {
            let labeled = app.buttons["我的周计划"]
            XCTAssertTrue(labeled.waitForExistence(timeout: 2))
            labeled.tap()
        }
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

private extension XCUIElement {
    func clearAndType(_ text: String) {
        guard let current = value as? String else {
            tap()
            typeText(text)
            return
        }
        tap()
        let delete = String(repeating: XCUIKeyboardKey.delete.rawValue, count: current.count)
        typeText(delete + text)
    }
}
