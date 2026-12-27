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
        assertWeekdayLabelsVisible(app)
        XCTAssertTrue(app.staticTexts["今天没来得及完成？写句原因告诉爸爸"].exists)
        XCTAssertTrue(app.staticTexts["不错不错，昨天跳绳和钢琴都很认真，今天也继续加油呀！"].exists)
        XCTAssertFalse(app.staticTexts["0/0"].exists)
        assertDailyPoemVisible(app)
    }

    func testRecordSubmitShowsSuccessToastBeforeDelayedHomeRefresh() {
        let app = launchFixture("record-submit-fast-feedback")
        XCTAssertTrue(app.staticTexts["今日打卡"].waitForExistence(timeout: 6) || app.buttons["home.goRecord.阅读"].waitForExistence(timeout: 2))
        let goReading = app.buttons["home.goRecord.阅读"]
        XCTAssertTrue(goReading.waitForExistence(timeout: 6))
        goReading.tap()
        let twenty = app.buttons["record.minutes.20"]
        XCTAssertTrue(twenty.waitForExistence(timeout: 4) || app.buttons["20 分钟"].waitForExistence(timeout: 1))
        (twenty.exists ? twenty : app.buttons["20 分钟"]).tap()
        let record = app.buttons["记好啦"]
        XCTAssertTrue(record.waitForExistence(timeout: 4))
        record.tap()
        let toast = app.staticTexts["record.success.toast"]
        let toastFallback = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "已记好啦")).firstMatch
        XCTAssertTrue(
            toast.waitForExistence(timeout: 2) || toastFallback.waitForExistence(timeout: 1),
            "success toast should appear without waiting for the delayed home refresh"
        )
        XCTAssertTrue(app.staticTexts["今日打卡"].waitForExistence(timeout: 6) || app.buttons["home.weeklyPlan"].waitForExistence(timeout: 2))
    }

    func testHomeDailyPoemShowsTitleQuoteAuthorAndAppreciation() {
        let app = launchFixture("home-v6")
        XCTAssertTrue(app.staticTexts["今日打卡"].waitForExistence(timeout: 6))
        assertDailyPoemVisible(app)
        XCTAssertFalse(app.staticTexts["今天的一句话"].exists)
    }

    func testHomeDailyPoemLongAppreciationWrapsWithoutHidingLeftColumn() {
        let app = launchFixture("home-daily-poem-long")
        XCUIDevice.shared.orientation = .landscapeLeft
        XCTAssertTrue(app.staticTexts["今日打卡"].waitForExistence(timeout: 6))

        let appreciationCopy = "六瓣雪花飘进窗前，坐在屋里看着翠绿的竹子慢慢变成一片银白，冬天也悄悄变得浪漫起来。"
        XCTAssertGreaterThanOrEqual(appreciationCopy.count, 40)
        XCTAssertLessThanOrEqual(appreciationCopy.count, 50)

        let quote = poemElement(app, identifier: "home.dailyPoem.quote", fallback: "“六出飞花入户时，坐看青竹变琼枝。如今好上高楼望，盖尽人间恶路岐。”")
        let author = poemElement(app, identifier: "home.dailyPoem.author", fallback: "唐·高骈《对雪》全诗出处")
        let appreciation = poemElement(app, identifier: "home.dailyPoem.appreciation", fallback: appreciationCopy)
        XCTAssertTrue(quote.waitForExistence(timeout: 4))
        XCTAssertTrue(author.waitForExistence(timeout: 4))
        XCTAssertTrue(appreciation.waitForExistence(timeout: 4))
        XCTAssertEqual(quote.label, "“六出飞花入户时，坐看青竹变琼枝。如今好上高楼望，盖尽人间恶路岐。”")
        XCTAssertEqual(author.label, "唐·高骈《对雪》全诗出处")
        XCTAssertEqual(appreciation.label, appreciationCopy)
        XCTAssertFalse(appreciation.label.contains("…"))
        XCTAssertFalse(quote.label.contains("…"))
        XCTAssertFalse(author.label.contains("…"))
        XCTAssertGreaterThan(appreciation.frame.height, 36, "long appreciation should wrap onto multiple lines")
        XCTAssertGreaterThan(quote.frame.height, 28, "long quote should wrap instead of truncating")
        XCTAssertTrue(app.windows.firstMatch.frame.intersects(appreciation.frame), "appreciation should stay on screen")

        revealLeftColumnCoreElements(app)
        let dadTitle = app.staticTexts["爸爸留的话"]
        let weekTitle = app.staticTexts["本周坚持"]
        XCTAssertTrue(dadTitle.waitForExistence(timeout: 4), "爸爸留的话 should remain available")
        XCTAssertTrue(weekTitle.waitForExistence(timeout: 4), "本周坚持 should remain available")
        XCTAssertTrue(app.windows.firstMatch.frame.intersects(dadTitle.frame), "爸爸留的话 should remain visible")
        XCTAssertTrue(app.windows.firstMatch.frame.intersects(weekTitle.frame), "本周坚持 should remain visible")
        XCTAssertGreaterThan(dadTitle.frame.height, 12)
        XCTAssertGreaterThan(weekTitle.frame.height, 12)

        let longestSide = max(UIScreen.main.bounds.width, UIScreen.main.bounds.height)
        let tag = longestSide >= 1300 ? "13in" : "11in"
        let shot = XCUIScreen.main.screenshot()
        try? shot.pngRepresentation.write(to: URL(fileURLWithPath: "/opt/cursor/artifacts/home_daily_poem_ipad_\(tag).png"))
    }

    func testUnifiedActivityManageEditsPresetAndDeletesFromPlanAndPicker() {
        let app = launchFixture("activity-manage")
        openWeeklyPlan(app)
        XCTAssertTrue(app.buttons["＋ 我的项目"].waitForExistence(timeout: 6) || app.buttons["+ 我的项目"].waitForExistence(timeout: 2))
        (app.buttons["＋ 我的项目"].exists ? app.buttons["＋ 我的项目"] : app.buttons["+ 我的项目"]).tap()
        XCTAssertTrue(app.staticTexts["我的项目"].waitForExistence(timeout: 6))
        XCTAssertTrue(app.staticTexts["管理所有打卡项目"].exists)
        XCTAssertTrue(app.buttons["新增项目"].exists || app.buttons["activity.manage.create"].exists)
        XCTAssertFalse(app.staticTexts["自定义项目"].exists)
        XCTAssertFalse(app.staticTexts["预置项目"].exists)
        XCTAssertFalse(app.staticTexts["预置"].exists)
        XCTAssertFalse(app.staticTexts["自定义"].exists)
        XCTAssertFalse(app.buttons["新增自定义项目"].exists)
        XCTAssertTrue(app.staticTexts["钢琴"].waitForExistence(timeout: 4))
        XCTAssertTrue(app.staticTexts["按分钟记录"].exists)
        XCTAssertFalse(app.staticTexts["分钟 · 分钟"].exists)
        XCTAssertTrue(app.staticTexts["按次数（个）记录"].exists)
        let editPiano = app.buttons["activity.manage.edit.钢琴"]
        let deletePiano = app.buttons["activity.manage.delete.钢琴"]
        XCTAssertTrue(editPiano.waitForExistence(timeout: 4))
        XCTAssertTrue(deletePiano.exists)

        editPiano.tap()
        let nameField = app.textFields["activity.manage.name"].exists ? app.textFields["activity.manage.name"] : app.textFields["项目名称，1 到 12 个字"]
        XCTAssertTrue(nameField.waitForExistence(timeout: 4))
        nameField.tap()
        nameField.clearAndType("钢琴课")
        (app.buttons["activity.manage.save"].exists ? app.buttons["activity.manage.save"] : app.buttons["保存"]).tap()
        XCTAssertTrue(app.staticTexts["钢琴课"].waitForExistence(timeout: 6))

        XCTAssertTrue(app.staticTexts["阅读"].waitForExistence(timeout: 4))
        let deleteReading = app.buttons["activity.manage.delete.阅读"]
        XCTAssertTrue(deleteReading.waitForExistence(timeout: 4))
        deleteReading.tap()
        XCTAssertTrue(app.staticTexts["删除后将从我的项目、周计划和记一下中隐藏，但不会影响历史打卡记录和个人最佳"].waitForExistence(timeout: 4))
        (app.buttons["activity.manage.deleteConfirm.confirm"].exists ? app.buttons["activity.manage.deleteConfirm.confirm"] : app.buttons["确认删除"]).tap()
        XCTAssertTrue(app.staticTexts["已删除。历史打卡记录和个人最佳都还在。"].waitForExistence(timeout: 6))
        XCTAssertFalse(app.staticTexts["阅读"].exists)

        if app.navigationBars.buttons.element(boundBy: 0).waitForExistence(timeout: 3) {
            app.navigationBars.buttons.element(boundBy: 0).tap()
        } else if app.buttons["返回"].waitForExistence(timeout: 2) {
            app.buttons["返回"].tap()
        }
        XCTAssertTrue(app.staticTexts["我的周计划"].waitForExistence(timeout: 6))
        XCTAssertTrue(app.buttons["钢琴课"].waitForExistence(timeout: 4) || app.buttons["钢琴"].exists)
        XCTAssertFalse(app.buttons["阅读"].exists)

        app.buttons["返回"].tap()
        XCTAssertTrue(app.buttons["home.weeklyPlan"].waitForExistence(timeout: 6) || app.staticTexts["今日打卡"].waitForExistence(timeout: 2))
        let extra = app.buttons["home.extraPractice"]
        XCTAssertTrue(extra.waitForExistence(timeout: 4) || app.buttons["额外加练，记录计划外的活动"].waitForExistence(timeout: 2))
        (extra.exists ? extra : app.buttons["额外加练，记录计划外的活动"]).tap()
        XCTAssertTrue(app.staticTexts["记一下 · 兴趣与运动"].waitForExistence(timeout: 6))
        XCTAssertTrue(app.staticTexts["钢琴课"].waitForExistence(timeout: 4) || app.staticTexts["钢琴"].exists)
        XCTAssertFalse(app.staticTexts["阅读"].exists)
    }

    func testActivityManageShowsFriendlyStateConflictWhenMetricLocked() {
        let app = launchFixture("activity-manage-conflict")
        openWeeklyPlan(app)
        (app.buttons["＋ 我的项目"].exists ? app.buttons["＋ 我的项目"] : app.buttons["+ 我的项目"]).tap()
        XCTAssertTrue(app.staticTexts["钢琴"].waitForExistence(timeout: 6))
        let editPiano = app.buttons["activity.manage.edit.钢琴"]
        XCTAssertTrue(editPiano.waitForExistence(timeout: 4))
        editPiano.tap()
        XCTAssertTrue(app.buttons["次数"].waitForExistence(timeout: 4) || app.segmentedControls.buttons["次数"].waitForExistence(timeout: 2))
        if app.segmentedControls.buttons["次数"].exists {
            app.segmentedControls.buttons["次数"].tap()
        } else {
            app.buttons["次数"].tap()
        }
        (app.buttons["activity.manage.save"].exists ? app.buttons["activity.manage.save"] : app.buttons["保存"]).tap()
        XCTAssertTrue(app.staticTexts["已有记录的项目不能修改记录方式或单位"].waitForExistence(timeout: 6))
        XCTAssertFalse(app.staticTexts["STATE_CONFLICT"].exists)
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
        XCTAssertTrue(app.otherElements["record.edit.page"].waitForExistence(timeout: 4) || app.staticTexts["改一下这次记下的成绩"].waitForExistence(timeout: 2))
        XCTAssertTrue(app.staticTexts["record.value"].waitForExistence(timeout: 3) || app.staticTexts["20"].exists)
        XCTAssertFalse(app.staticTexts["修改今日记录 · 英语"].exists)
        XCTAssertFalse(app.textFields["home.recordEdit.value"].exists)
        if app.navigationBars.buttons.element(boundBy: 0).waitForExistence(timeout: 2) {
            app.navigationBars.buttons.element(boundBy: 0).tap()
        }

        XCTAssertTrue(app.buttons["home.edit.钢琴"].waitForExistence(timeout: 4))
        app.buttons["home.edit.钢琴"].tap()
        XCTAssertTrue(app.otherElements["record.edit.page"].waitForExistence(timeout: 4) || app.staticTexts["改一下这次记下的成绩"].waitForExistence(timeout: 2))
        XCTAssertTrue(app.staticTexts["25"].waitForExistence(timeout: 3) || app.staticTexts["record.value"].waitForExistence(timeout: 1))
        XCTAssertFalse(app.staticTexts["修改今日记录 · 钢琴"].exists)
        let thirty = app.buttons["record.minutes.30"].exists ? app.buttons["record.minutes.30"] : app.buttons["30 分钟"]
        XCTAssertTrue(thirty.waitForExistence(timeout: 3))
        thirty.tap()
        XCTAssertTrue(app.staticTexts["30"].waitForExistence(timeout: 3) || app.staticTexts["record.value"].exists)
        XCTAssertTrue(app.buttons["保存修改"].exists || app.buttons["record.edit.save"].exists)
        (app.buttons["record.edit.save"].exists ? app.buttons["record.edit.save"] : app.buttons["保存修改"]).tap()
        XCTAssertTrue(app.staticTexts["已改好啦"].waitForExistence(timeout: 4) || app.staticTexts["30 分钟"].waitForExistence(timeout: 4))
        XCTAssertTrue(app.staticTexts["30 分钟"].waitForExistence(timeout: 4))
        XCTAssertTrue(app.buttons["home.edit.钢琴"].waitForExistence(timeout: 4))
        XCTAssertFalse(app.staticTexts["今日 2 次"].exists)
        XCTAssertFalse(app.staticTexts["生成打卡图"].exists)
        XCTAssertFalse(app.staticTexts["修改今日记录 · 钢琴"].exists)
    }

    func testHomeIncompleteReasonFreeTextAndEcho() {
        let app = launchFixture("home-reason")
        XCTAssertTrue(app.staticTexts["已告诉爸爸：今天下课晚了"].waitForExistence(timeout: 6))
        if app.buttons["home.incompleteReason.edit"].waitForExistence(timeout: 3) {
            app.buttons["home.incompleteReason.edit"].tap()
        } else if app.buttons["修改未完成原因"].waitForExistence(timeout: 2) {
            app.buttons["修改未完成原因"].tap()
        } else {
            app.buttons["修改"].tap()
        }
        XCTAssertTrue(app.staticTexts["告诉爸爸今天的情况"].waitForExistence(timeout: 4))
        assertIncompleteReasonModalIsTextOnly(app)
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
        assertIncompleteReasonModalIsTextOnly(app)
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
        XCTAssertTrue(app.buttons["home.incompleteReason.edit"].exists || app.buttons["修改未完成原因"].exists || app.buttons["修改"].exists)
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

    func testHomeIncompleteReasonModalHidesVoiceAndSubmitsHomeworkChip() {
        let app = launchFixture("home-reason-submit")
        let entryCopy = "今天没来得及完成？写句原因告诉爸爸"
        XCTAssertTrue(app.staticTexts[entryCopy].waitForExistence(timeout: 6))
        openIncompleteReasonEntry(app, entryCopy: entryCopy)
        XCTAssertTrue(app.staticTexts["告诉爸爸今天的情况"].waitForExistence(timeout: 4))
        assertIncompleteReasonModalIsTextOnly(app)
        XCTAssertTrue(app.buttons["今天作业多"].waitForExistence(timeout: 3) || app.buttons["reason.quick.今天作业多"].waitForExistence(timeout: 1))
        XCTAssertTrue(app.staticTexts["选一个原因，也可以自己写一句"].exists)
        XCTAssertTrue(app.staticTexts["也可以自己写一句"].exists)
        XCTAssertTrue(app.buttons["告诉爸爸"].exists)
        XCTAssertTrue(app.buttons["取消"].exists)

        let shot = XCUIScreen.main.screenshot()
        try? shot.pngRepresentation.write(to: URL(fileURLWithPath: "/opt/cursor/artifacts/incomplete_reason_modal.png"))

        let homework = app.buttons["reason.quick.今天作业多"].exists ? app.buttons["reason.quick.今天作业多"] : app.buttons["今天作业多"]
        homework.tap()
        app.buttons["告诉爸爸"].tap()
        XCTAssertTrue(
            app.staticTexts["谢谢你告诉爸爸，今天辛苦啦，先休息一下吧"].waitForExistence(timeout: 5)
                || app.staticTexts["已告诉爸爸：今天作业多"].waitForExistence(timeout: 5)
        )
        XCTAssertTrue(app.staticTexts["已告诉爸爸：今天作业多"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts[entryCopy].exists)
    }

    func testGrowthRecordV1CalendarDetailAndPersonalBest() {
        let app = launchFixture("growth-v1")
        openGrowth(app)
        XCTAssertTrue(app.buttons["growth.segment.calendar"].waitForExistence(timeout: 6) || app.buttons["打卡日历"].waitForExistence(timeout: 2))
        XCTAssertTrue(app.buttons["growth.segment.personalBest"].exists || app.buttons["个人最佳"].exists)
        XCTAssertFalse(app.staticTexts["兴趣运动"].exists)
        XCTAssertFalse(app.buttons["兴趣运动"].exists)
        XCTAssertFalse(app.buttons["查看这一天的详情"].exists)
        XCTAssertTrue(app.staticTexts["12 月 26 日 · 今天"].waitForExistence(timeout: 6) || app.staticTexts["growth.detail.title"].waitForExistence(timeout: 1))
        XCTAssertTrue(app.staticTexts["颠球"].waitForExistence(timeout: 4))
        XCTAssertTrue(app.staticTexts["待完成"].exists)
        XCTAssertTrue(app.staticTexts["12 个"].waitForExistence(timeout: 4))
        XCTAssertFalse(app.staticTexts["已完成"].exists)
        XCTAssertTrue(app.staticTexts["额外加练"].exists)
        XCTAssertTrue(app.staticTexts["钢琴"].exists)
        XCTAssertTrue(app.staticTexts["舞蹈"].exists)
        XCTAssertTrue(app.staticTexts["跳绳"].exists)
        XCTAssertTrue(app.staticTexts["20 分钟 × 2"].exists || app.staticTexts["20 分钟 × 2 (共 40 分钟)"].exists)
        XCTAssertTrue(app.staticTexts["(共 40 分钟)"].exists || app.staticTexts["20 分钟 × 2 (共 40 分钟)"].exists)
        XCTAssertTrue(app.staticTexts["50 分钟"].exists)
        XCTAssertTrue(app.staticTexts["20 个"].exists)
        XCTAssertFalse(app.staticTexts["加练"].exists)
        let extra26 = app.otherElements["growth.detail.extra"]
        XCTAssertTrue(extra26.waitForExistence(timeout: 2) || app.staticTexts["额外加练"].exists)
        if extra26.exists {
            XCTAssertFalse(extra26.staticTexts["颠球"].exists)
            XCTAssertFalse(extra26.staticTexts["12 个"].exists)
            XCTAssertFalse(extra26.staticTexts["加练"].exists)
        }
        XCTAssertTrue(app.staticTexts["爸爸留的话"].exists)
        XCTAssertTrue(app.staticTexts["不错不错，继续加油"].exists)
        XCTAssertFalse(app.buttons["播放留言"].exists)
        XCTAssertFalse(app.staticTexts["播放留言"].exists)

        let day25 = app.buttons["growth.calendar.day.2026-12-25"]
        XCTAssertTrue(day25.waitForExistence(timeout: 4))
        day25.tap()
        XCTAssertTrue(app.staticTexts["12 月 25 日 · 周五"].waitForExistence(timeout: 6))
        XCTAssertTrue(app.staticTexts["那天跳绳从 86 个练到 120 个，真坚持！"].waitForExistence(timeout: 4))
        XCTAssertTrue(app.staticTexts["跳绳"].waitForExistence(timeout: 4))
        XCTAssertTrue(app.staticTexts["120 个"].waitForExistence(timeout: 4))
        XCTAssertTrue(app.staticTexts["86 个"].exists)
        XCTAssertFalse(app.staticTexts["加练"].exists)
        XCTAssertFalse(app.staticTexts["已完成"].exists)
        let plan25 = app.otherElements["growth.detail.plan"]
        if plan25.waitForExistence(timeout: 2) {
            XCTAssertTrue(plan25.staticTexts["120 个"].exists)
            XCTAssertFalse(plan25.staticTexts["已完成"].exists)
            XCTAssertFalse(plan25.staticTexts["86 个"].exists)
        }
        let extra25 = app.otherElements["growth.detail.extra"]
        if extra25.waitForExistence(timeout: 2) {
            XCTAssertTrue(extra25.staticTexts["跳绳"].exists)
            XCTAssertTrue(extra25.staticTexts["86 个"].exists)
            XCTAssertFalse(extra25.staticTexts["120 个"].exists)
            XCTAssertFalse(extra25.staticTexts["加练"].exists)
        }
        XCTAssertFalse(app.buttons["查看这一天的详情"].exists)

        if app.buttons["growth.segment.personalBest"].waitForExistence(timeout: 3) {
            app.buttons["growth.segment.personalBest"].tap()
        } else {
            app.buttons["个人最佳"].tap()
        }
        XCTAssertTrue(app.staticTexts["只和自己比，每一次进步都值得开心"].waitForExistence(timeout: 6))
        XCTAssertTrue(app.staticTexts["已有 4 项纪录"].exists)
        XCTAssertTrue(app.staticTexts["跳绳"].exists)
        XCTAssertTrue(app.staticTexts["一次最多"].exists)
        XCTAssertTrue(app.staticTexts["单次最长"].exists)
        XCTAssertTrue(app.staticTexts["2026 年 12 月 25 日 达到"].waitForExistence(timeout: 4) || app.staticTexts["2026 年 12 月 26 日 达到"].exists)
        XCTAssertFalse(app.staticTexts["12 月 25 日 达到"].exists)
        XCTAssertFalse(app.buttons["全部突破记录"].exists)
        XCTAssertFalse(app.staticTexts["兴趣运动"].exists)
        let ropeCard = app.otherElements["growth.personalBest.跳绳"]
        if ropeCard.waitForExistence(timeout: 3) {
            ropeCard.tap()
        } else {
            app.staticTexts["跳绳"].tap()
        }
        XCTAssertTrue(app.staticTexts["个人最佳"].waitForExistence(timeout: 3))
        XCTAssertFalse(app.staticTexts["突破记录"].exists)
        XCTAssertTrue(app.staticTexts["只和自己比，每一次进步都值得开心"].exists)
    }

    func testHomeWeekdayLabelsStayVisibleAndExtraPickerHidesTodayRecords() {
        let app = launchFixture("home-v6")
        XCTAssertTrue(app.staticTexts["本周坚持"].waitForExistence(timeout: 6))
        XCUIDevice.shared.orientation = .landscapeLeft
        sleep(1)
        assertWeekdayLabelsVisible(app)
        let shot = XCUIScreen.main.screenshot()
        try? shot.pngRepresentation.write(to: URL(fileURLWithPath: "/opt/cursor/artifacts/home-weekly-streak-fixed.png"))

        let extra = app.buttons["home.extraPractice"]
        XCTAssertTrue(extra.waitForExistence(timeout: 4) || app.buttons["额外加练，记录计划外的活动"].waitForExistence(timeout: 2))
        (extra.exists ? extra : app.buttons["额外加练，记录计划外的活动"]).tap()
        XCTAssertTrue(app.staticTexts["记一下 · 兴趣与运动"].waitForExistence(timeout: 6))
        XCTAssertTrue(app.buttons["＋ 我的项目"].exists || app.buttons["+ 我的项目"].exists)
        XCTAssertFalse(app.staticTexts["今天已记录"].exists)
        XCTAssertFalse(app.buttons["改一下"].exists)
        XCTAssertFalse(app.buttons["打卡图"].exists)
        XCTAssertFalse(app.staticTexts["打卡图"].exists)
    }

    func testSecondCustomActivityAppearsInRecordPickerAndOpensRecordScreen() {
        let app = launchFixture("custom-activity-picker")
        let extra = app.buttons["home.extraPractice"]
        XCTAssertTrue(extra.waitForExistence(timeout: 6) || app.buttons["额外加练，记录计划外的活动"].waitForExistence(timeout: 2))
        (extra.exists ? extra : app.buttons["额外加练，记录计划外的活动"]).tap()
        XCTAssertTrue(app.staticTexts["记一下 · 兴趣与运动"].waitForExistence(timeout: 6))
        XCTAssertTrue(app.staticTexts["画画"].waitForExistence(timeout: 4))

        (app.buttons["＋ 我的项目"].exists ? app.buttons["＋ 我的项目"] : app.buttons["+ 我的项目"]).tap()
        XCTAssertTrue(app.staticTexts["我的项目"].waitForExistence(timeout: 6))
        (app.buttons["activity.manage.create"].exists ? app.buttons["activity.manage.create"] : app.buttons["新增项目"]).tap()
        let nameField = app.textFields["activity.manage.name"].exists ? app.textFields["activity.manage.name"] : app.textFields["项目名称，1 到 12 个字"]
        XCTAssertTrue(nameField.waitForExistence(timeout: 4))
        nameField.tap()
        nameField.typeText("书法")
        (app.buttons["activity.manage.save"].exists ? app.buttons["activity.manage.save"] : app.buttons["添加"]).tap()
        XCTAssertTrue(app.staticTexts["书法"].waitForExistence(timeout: 6))
        XCTAssertTrue(app.staticTexts["画画"].exists)

        if app.navigationBars.buttons.element(boundBy: 0).waitForExistence(timeout: 3) {
            app.navigationBars.buttons.element(boundBy: 0).tap()
        } else if app.buttons["返回"].waitForExistence(timeout: 2) {
            app.buttons["返回"].tap()
        }
        XCTAssertTrue(app.staticTexts["记一下 · 兴趣与运动"].waitForExistence(timeout: 6))
        XCTAssertTrue(app.staticTexts["画画"].waitForExistence(timeout: 4))
        XCTAssertTrue(app.staticTexts["书法"].waitForExistence(timeout: 4))

        let calligraphy = app.buttons["record.picker.01CSTM00000000000000000001"]
        if calligraphy.waitForExistence(timeout: 3) {
            calligraphy.tap()
        } else {
            app.staticTexts["书法"].tap()
        }
        XCTAssertTrue(app.staticTexts["书法"].waitForExistence(timeout: 6))
        XCTAssertTrue(app.buttons["记好啦"].waitForExistence(timeout: 4) || app.otherElements["record.page"].waitForExistence(timeout: 2))
        XCTAssertTrue(app.staticTexts["这次连续练习了多久？"].exists || app.staticTexts["记一次连续练习的时长"].exists)
    }

    func testSoftDeletedPianoKeepsHomeUnitAndPersonalBestDurationLabel() {
        let app = launchFixture("piano-soft-deleted")
        XCTAssertTrue(app.staticTexts["今日打卡"].waitForExistence(timeout: 6))
        XCTAssertTrue(app.staticTexts["钢琴"].waitForExistence(timeout: 4))
        XCTAssertTrue(app.staticTexts["20 分钟"].waitForExistence(timeout: 4))
        XCTAssertFalse(app.staticTexts["20"].exists)

        openGrowth(app)
        if app.buttons["growth.segment.personalBest"].waitForExistence(timeout: 4) {
            app.buttons["growth.segment.personalBest"].tap()
        } else {
            app.buttons["个人最佳"].tap()
        }
        XCTAssertTrue(app.staticTexts["个人最佳"].waitForExistence(timeout: 6))
        let pianoCard = app.otherElements["growth.personalBest.钢琴"]
        XCTAssertTrue(pianoCard.waitForExistence(timeout: 6) || app.staticTexts["钢琴"].waitForExistence(timeout: 2))
        XCTAssertTrue(app.staticTexts["单次最长"].waitForExistence(timeout: 4))
        if pianoCard.exists {
            XCTAssertTrue(pianoCard.staticTexts["单次最长"].exists)
            XCTAssertFalse(pianoCard.staticTexts["一次最多"].exists)
        }
        XCTAssertTrue(app.staticTexts["一次最多"].exists)
    }

    func testSoftDeletedPianoStaysHiddenFromPickersAndNextWeekPlanAfterReload() {
        let app = launchFixture("piano-soft-deleted")
        XCTAssertTrue(app.staticTexts["今日打卡"].waitForExistence(timeout: 6))
        XCTAssertTrue(app.staticTexts["20 分钟"].waitForExistence(timeout: 4))

        let extra = app.buttons["home.extraPractice"]
        XCTAssertTrue(extra.waitForExistence(timeout: 4) || app.buttons["额外加练，记录计划外的活动"].waitForExistence(timeout: 2))
        (extra.exists ? extra : app.buttons["额外加练，记录计划外的活动"]).tap()
        XCTAssertTrue(app.staticTexts["记一下 · 兴趣与运动"].waitForExistence(timeout: 6))
        XCTAssertTrue(app.staticTexts["跳绳"].waitForExistence(timeout: 4))
        XCTAssertFalse(app.staticTexts["钢琴"].exists)
        XCTAssertFalse(app.buttons["record.picker.01PIANO0000000000000000001"].exists)

        (app.buttons["＋ 我的项目"].exists ? app.buttons["＋ 我的项目"] : app.buttons["+ 我的项目"]).tap()
        XCTAssertTrue(app.staticTexts["我的项目"].waitForExistence(timeout: 6))
        XCTAssertTrue(app.staticTexts["跳绳"].waitForExistence(timeout: 4))
        XCTAssertFalse(app.staticTexts["钢琴"].exists)
        XCTAssertFalse(app.buttons["activity.manage.delete.钢琴"].exists)

        if app.navigationBars.buttons.element(boundBy: 0).waitForExistence(timeout: 3) {
            app.navigationBars.buttons.element(boundBy: 0).tap()
        } else if app.buttons["返回"].waitForExistence(timeout: 2) {
            app.buttons["返回"].tap()
        }
        if app.navigationBars.buttons.element(boundBy: 0).waitForExistence(timeout: 3) {
            app.navigationBars.buttons.element(boundBy: 0).tap()
        } else if app.buttons["返回"].waitForExistence(timeout: 2) {
            app.buttons["返回"].tap()
        }
        XCTAssertTrue(app.staticTexts["今日打卡"].waitForExistence(timeout: 6))

        openWeeklyPlan(app)
        XCTAssertTrue(app.buttons["周一  12.28"].waitForExistence(timeout: 6) || app.staticTexts["周一  12.28"].waitForExistence(timeout: 2))
        XCTAssertTrue(app.staticTexts["可添加项目"].waitForExistence(timeout: 4))
        XCTAssertTrue(app.buttons["跳绳"].waitForExistence(timeout: 4) || app.buttons["英语"].exists)
        XCTAssertFalse(app.buttons["钢琴"].exists)
        XCTAssertFalse(app.staticTexts["钢琴"].exists)

        app.buttons["返回"].tap()
        XCTAssertTrue(app.staticTexts["今日打卡"].waitForExistence(timeout: 6))
        openGrowth(app)
        if app.buttons["growth.segment.personalBest"].waitForExistence(timeout: 4) {
            app.buttons["growth.segment.personalBest"].tap()
        } else {
            app.buttons["个人最佳"].tap()
        }
        XCTAssertTrue(app.staticTexts["单次最长"].waitForExistence(timeout: 6))
        XCTAssertTrue(app.staticTexts["钢琴"].exists)
    }

    func testHomeAllCompleteKeepsSingleGenerateTodayCardButton() {
        let app = launchFixture("home-complete")
        XCTAssertTrue(app.staticTexts["今日打卡"].waitForExistence(timeout: 6))
        XCTAssertTrue(app.staticTexts["已完成 4/4 项"].waitForExistence(timeout: 4) || app.staticTexts["4/4"].waitForExistence(timeout: 2))
        let generateButtons = app.buttons.matching(NSPredicate(format: "label == %@", "生成今日打卡图"))
        XCTAssertEqual(generateButtons.count, 1)
        XCTAssertTrue(app.buttons["home.shareToday"].exists || generateButtons.firstMatch.exists)
    }

    func testHomeLatestDadNoteOpensGrowthCalendarOnThatDate() {
        let app = launchFixture("home-latest-note")
        XCTAssertTrue(app.staticTexts["爸爸留的话"].waitForExistence(timeout: 6))
        XCTAssertTrue(app.staticTexts["12 月 25 日"].exists)
        XCTAssertTrue(app.staticTexts["查看当天打卡 ›"].exists)
        XCTAssertTrue(app.staticTexts["那天跳绳从 86 个练到 120 个，真坚持！"].exists)
        XCTAssertFalse(app.buttons["播放留言"].exists)
        XCTAssertFalse(app.staticTexts["播放留言"].exists)
        if app.buttons["home.dadMessage"].waitForExistence(timeout: 3) {
            app.buttons["home.dadMessage"].tap()
        } else if app.buttons["查看当天打卡 ›"].waitForExistence(timeout: 2) {
            app.buttons["查看当天打卡 ›"].tap()
        } else {
            app.staticTexts["那天跳绳从 86 个练到 120 个，真坚持！"].tap()
        }
        XCTAssertTrue(app.buttons["growth.segment.calendar"].waitForExistence(timeout: 6) || app.staticTexts["打卡日历"].waitForExistence(timeout: 2))
        XCTAssertTrue(app.staticTexts["12 月 25 日 · 周五"].waitForExistence(timeout: 6))
        XCTAssertTrue(app.staticTexts["那天跳绳从 86 个练到 120 个，真坚持！"].waitForExistence(timeout: 4))
        XCTAssertTrue(app.staticTexts["120 个"].waitForExistence(timeout: 4))
        XCTAssertTrue(app.staticTexts["86 个"].exists)
        XCTAssertFalse(app.staticTexts["加练"].exists)
        app.buttons["growth.back"].tap()
        XCTAssertTrue(app.buttons["home.weeklyPlan"].waitForExistence(timeout: 6) || app.staticTexts["今日打卡"].waitForExistence(timeout: 2))
        XCTAssertTrue(app.staticTexts["爸爸留的话"].exists)
    }

    func testHomeHidesLatestDadNoteWhenMissingAndGrowthHidesVoiceOnlyNote() {
        let home = launchFixture("home-no-latest-note")
        XCTAssertTrue(home.staticTexts["今日打卡"].waitForExistence(timeout: 6))
        XCTAssertFalse(home.staticTexts["爸爸留的话"].exists)
        XCTAssertFalse(home.staticTexts["查看当天打卡 ›"].exists)
        XCTAssertFalse(home.staticTexts["爸爸还没有留言"].exists)

        let growth = launchFixture("growth-voice-only-note")
        openGrowth(growth)
        XCTAssertTrue(growth.staticTexts["打卡日历"].waitForExistence(timeout: 6) || growth.buttons["growth.segment.calendar"].waitForExistence(timeout: 2))
        XCTAssertFalse(growth.staticTexts["爸爸留的话"].waitForExistence(timeout: 2))
        XCTAssertFalse(growth.buttons["播放留言"].exists)
        XCTAssertFalse(growth.staticTexts["播放留言"].exists)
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

    private func assertDailyPoemVisible(_ app: XCUIApplication) {
        XCTAssertTrue(app.staticTexts["每日一诗"].waitForExistence(timeout: 4) || app.staticTexts["home.dailyPoem.title"].waitForExistence(timeout: 1))
        XCTAssertTrue(
            app.staticTexts["“六出飞花入户时，坐看青竹变琼枝。”"].waitForExistence(timeout: 4)
                || app.staticTexts["home.dailyPoem.quote"].waitForExistence(timeout: 1)
        )
        XCTAssertTrue(
            app.staticTexts["唐·高骈《对雪》"].waitForExistence(timeout: 4)
                || app.staticTexts["home.dailyPoem.author"].waitForExistence(timeout: 1)
        )
        XCTAssertTrue(
            app.staticTexts["六瓣雪花飘进窗前，坐在屋里看着翠绿的竹子慢慢变成一片银白，冬天也悄悄变得浪漫起来。"].waitForExistence(timeout: 4)
                || app.staticTexts["home.dailyPoem.appreciation"].waitForExistence(timeout: 1)
        )
        XCTAssertFalse(app.staticTexts["今天的一句话"].exists)
    }

    private func poemElement(_ app: XCUIApplication, identifier: String, fallback: String) -> XCUIElement {
        let identified = app.staticTexts[identifier]
        if identified.waitForExistence(timeout: 2) {
            return identified
        }
        return app.staticTexts[fallback]
    }

    private func revealLeftColumnCoreElements(_ app: XCUIApplication) {
        let window = app.windows.firstMatch.frame
        let dad = app.staticTexts["爸爸留的话"]
        let week = app.staticTexts["本周坚持"]
        let dadVisible = dad.exists && window.intersects(dad.frame) && dad.frame.height > 12
        let weekVisible = week.exists && window.intersects(week.frame) && week.frame.height > 12
        if dadVisible && weekVisible {
            return
        }
        let left = app.descendants(matching: .any)["home.leftColumn"]
        if left.waitForExistence(timeout: 2) {
            left.swipeUp()
        } else {
            app.swipeUp()
        }
    }

    private func assertWeekdayLabelsVisible(_ app: XCUIApplication) {
        for label in ["一", "二", "三", "四", "五", "六", "日"] {
            let identified = app.staticTexts["home.week.\(label)"]
            let fallback = app.staticTexts[label]
            let target = identified.waitForExistence(timeout: 3) ? identified : fallback
            XCTAssertTrue(target.exists, "weekday \(label) should be visible")
            XCTAssertGreaterThan(target.frame.width, 8, "weekday \(label) width")
            XCTAssertGreaterThan(target.frame.height, 8, "weekday \(label) height")
            XCTAssertTrue(app.windows.firstMatch.frame.intersects(target.frame), "weekday \(label) should stay on screen")
        }
    }

    private func openIncompleteReasonEntry(_ app: XCUIApplication, entryCopy: String) {
        let entryButton = app.buttons[entryCopy]
        XCTAssertTrue(entryButton.waitForExistence(timeout: 3) || app.staticTexts[entryCopy].exists)
        if entryButton.exists {
            entryButton.tap()
        } else {
            app.staticTexts[entryCopy].tap()
        }
    }

    private func assertIncompleteReasonModalIsTextOnly(_ app: XCUIApplication) {
        XCTAssertFalse(app.staticTexts["也可以说一句，语音是可选的"].exists)
        XCTAssertFalse(app.staticTexts["点一下，说一句"].exists)
        XCTAssertFalse(app.staticTexts["最长 30 秒"].exists)
        XCTAssertFalse(app.staticTexts["正在听你说"].exists)
        XCTAssertFalse(app.buttons["回听"].exists)
        XCTAssertFalse(app.buttons["重录"].exists)
        XCTAssertFalse(app.buttons["转成文字"].exists)
        XCTAssertFalse(app.staticTexts["不方便说话？选一个"].exists)
        XCTAssertFalse(app.buttons["作业多"].exists)
        XCTAssertFalse(app.buttons["下课晚了"].exists)
        XCTAssertFalse(app.buttons["有点累"].exists)
        XCTAssertTrue(app.buttons["今天下课晚了"].exists)
        XCTAssertTrue(app.buttons["今天作业多"].exists)
        XCTAssertTrue(app.buttons["今天去同学家玩了"].exists)
        XCTAssertTrue(app.buttons["今天太累了"].exists)
        XCTAssertTrue(app.buttons["今天有其他安排"].exists)
    }

    private func launchFixture(_ scenario: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["DADDYCOACH_UI_TEST"] = scenario
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 5))
        return app
    }

    private func openGrowth(_ app: XCUIApplication) {
        let identified = app.buttons["home.growth"]
        if identified.waitForExistence(timeout: 6) {
            identified.tap()
        } else {
            let labeled = app.buttons["成长记录"]
            XCTAssertTrue(labeled.waitForExistence(timeout: 2))
            labeled.tap()
        }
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
