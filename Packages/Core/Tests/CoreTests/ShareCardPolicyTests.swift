import Algorithms
import Domain
import Wire
import XCTest

final class ShareCardPolicyTests: XCTestCase {
    private let today = BusinessDate(iso: "2026-12-26")!

    func testDateLabelUsesShanghaiBusinessDayAndFullWeekday() {
        XCTAssertEqual(ShareCardPolicy.dateLabel(today), "2026.12.26 · 星期六")
        XCTAssertEqual(ShareCardPolicy.weekdayFullLabel(BusinessDate(iso: "2026-12-21")!), "星期一")
        XCTAssertTrue(ShareCardPolicy.isHistorical(BusinessDate(iso: "2026-12-22")!, today: today))
        XCTAssertFalse(ShareCardPolicy.isHistorical(today, today: today))
    }

    func testNormalSingleCardHidesNicknameAndUsesStableCopy() {
        let result = ShareCardPolicy.buildSingle(recordId: "r-piano", context: sampleContext())
        guard case .ready(let model) = result else {
            return XCTFail("expected ready card")
        }
        XCTAssertEqual(model.kind, .singleNormal)
        XCTAssertEqual(model.title, "今天，我做到了！")
        XCTAssertEqual(model.primaryName, "钢琴")
        XCTAssertEqual(model.primaryScore?.valueText, "25")
        XCTAssertEqual(model.primaryScore?.unitText, "分钟")
        XCTAssertEqual(model.encouragement, "每一次坚持，都值得开心！")
        XCTAssertEqual(model.brand, "DaddyCoach")
        XCTAssertFalse(model.showsPBBadge)
        XCTAssertNil(model.pbDeltaCaption)
        XCTAssertEqual(model.streakCaption, "已连续打卡 5 天")
        XCTAssertFalse(model.accessibilitySummary.contains("小明"))
        XCTAssertTrue(ShareCardPolicy.privacyLeakProbe(model).isEmpty)
        XCTAssertEqual(model.heroIllustration, .pianoHero)
    }

    func testCompletionOnlySingleCardHasNoInventedNumber() {
        var context = sampleContext()
        context.records = [
            ShareCardRecordSnapshot(
                id: "r-dance",
                activityTypeId: "dance",
                value: nil,
                unit: nil,
                completedAt: "2026-12-26T18:40:00+08:00",
                businessDate: today,
                source: "optional",
                isBreakthrough: false,
                version: 1
            )
        ]
        guard case .ready(let model) = ShareCardPolicy.buildSingle(recordId: "r-dance", context: context) else {
            return XCTFail("expected ready card")
        }
        XCTAssertEqual(model.primaryScore?.completionText, "已完成")
        XCTAssertNil(model.primaryScore?.valueText)
        XCTAssertNil(model.primaryScore?.unitText)
        XCTAssertEqual(model.heroIllustration, .dance)
    }

    func testBreakthroughRequiresServerConfirmationAndValidDelta() {
        var context = sampleContext()
        context.records = [ropeRecord(value: 128, breakthrough: true)]
        context.pbOutcome = "breakthrough"
        context.breakthroughs = [
            ShareCardBreakthroughSnapshot(
                recordId: "r-rope",
                activityTypeId: "rope",
                unit: "个",
                previousValue: 120,
                newValue: 128,
                delta: 8
            )
        ]
        guard case .ready(let model) = ShareCardPolicy.buildSingle(recordId: "r-rope", context: context) else {
            return XCTFail("expected PB card")
        }
        XCTAssertEqual(model.kind, .singlePB)
        XCTAssertEqual(model.title, "我又突破自己啦！")
        XCTAssertTrue(model.showsPBBadge)
        XCTAssertEqual(model.pbDeltaCaption, "比上次最佳多 8 个")
        XCTAssertEqual(model.encouragement, "又一次，超越了自己！")
        XCTAssertEqual(model.heroIllustration, .ropeHero)
    }

    func testMissingDeltaStillShowsBadgeWithoutInventingGain() {
        var context = sampleContext()
        context.records = [ropeRecord(value: 128, breakthrough: true)]
        context.breakthroughs = []
        guard case .ready(let model) = ShareCardPolicy.buildSingle(recordId: "r-rope", context: context) else {
            return XCTFail("expected PB card")
        }
        XCTAssertTrue(model.showsPBBadge)
        XCTAssertNil(model.pbDeltaCaption)
    }

    func testContradictoryDeltaIsHidden() {
        var context = sampleContext()
        context.records = [ropeRecord(value: 128, breakthrough: true)]
        context.breakthroughs = [
            ShareCardBreakthroughSnapshot(
                activityTypeId: "rope",
                unit: "个",
                previousValue: 120,
                newValue: 128,
                delta: 3
            )
        ]
        guard case .ready(let model) = ShareCardPolicy.buildSingle(recordId: "r-rope", context: context) else {
            return XCTFail("expected PB card")
        }
        XCTAssertTrue(model.showsPBBadge)
        XCTAssertNil(model.pbDeltaCaption)
    }

    func testBaselineTiedNormalAndOfflineStayNormal() {
        for outcome in ["baseline", "tied", "normal", "not_applicable"] {
            var context = sampleContext()
            context.records = [ropeRecord(value: 86, breakthrough: false)]
            context.pbOutcome = outcome
            guard case .ready(let model) = ShareCardPolicy.buildSingle(recordId: "r-rope", context: context) else {
                return XCTFail("expected normal card for \(outcome)")
            }
            XCTAssertEqual(model.kind, .singleNormal, outcome)
            XCTAssertFalse(model.showsPBBadge, outcome)
        }

        var offline = sampleContext()
        offline.records = [
            ShareCardRecordSnapshot(
                id: "local-1",
                activityTypeId: "rope",
                value: 90,
                unit: "个",
                completedAt: "2026-12-26T19:00:00+08:00",
                businessDate: today,
                source: "extra",
                isBreakthrough: true,
                version: 1,
                confirmation: .offlinePending
            )
        ]
        guard case .ready(let model) = ShareCardPolicy.buildSingle(recordId: "local-1", context: offline) else {
            return XCTFail("offline card should still render")
        }
        XCTAssertEqual(model.kind, .singleNormal)
        XCTAssertFalse(model.showsPBBadge)
        XCTAssertEqual(model.primaryScore?.valueText, "90")
    }

    func testHistoricalSingleUsesOriginalBusinessDateAndDailyTitle() {
        var context = sampleContext()
        let history = BusinessDate(iso: "2026-12-22")!
        context.records = [
            ShareCardRecordSnapshot(
                id: "r-old",
                activityTypeId: "rope",
                value: 100,
                unit: "个",
                completedAt: "2026-12-22T18:00:00+08:00",
                businessDate: history,
                source: "extra",
                isBreakthrough: false,
                version: 1
            )
        ]
        context.checkIn = ShareCardCheckInSnapshot(
            status: "completed",
            plannedCount: 3,
            completedCount: 3,
            streakDays: 2,
            serverConfirmed: true
        )
        guard case .ready(let model) = ShareCardPolicy.buildSingle(recordId: "r-old", context: context) else {
            return XCTFail("expected historical card")
        }
        XCTAssertEqual(model.dateLabel, "2026.12.22 · 星期二")
        XCTAssertEqual(model.title, "当日打卡")
        XCTAssertEqual(model.streakCaption, "已连续打卡 2 天")
    }

    func testZeroOrMissingStreakFallsBackToConfirmedPlanProgress() {
        var context = sampleContext()
        context.checkIn = ShareCardCheckInSnapshot(
            status: "partial",
            plannedCount: 3,
            completedCount: 2,
            streakDays: 0,
            serverConfirmed: true
        )
        guard case .ready(let model) = ShareCardPolicy.buildSingle(recordId: "r-piano", context: context) else {
            return XCTFail("expected card")
        }
        XCTAssertNil(model.streakCaption)
        XCTAssertEqual(model.planFallbackCaption, "今日计划 2/3")

        context.checkIn = ShareCardCheckInSnapshot(
            status: "partial",
            plannedCount: 3,
            completedCount: 2,
            streakDays: 4,
            serverConfirmed: false
        )
        guard case .ready(let offline) = ShareCardPolicy.buildSingle(recordId: "r-piano", context: context) else {
            return XCTFail("expected card")
        }
        XCTAssertNil(offline.streakCaption)
        XCTAssertNil(offline.planFallbackCaption)
    }

    func testDailySummaryMergesDedupesAndOrdersPlanThenExtra() {
        var context = sampleContext()
        context.records = [
            pianoRecord(),
            ShareCardRecordSnapshot(
                id: "r-dance",
                activityTypeId: "dance",
                value: nil,
                unit: nil,
                completedAt: "2026-12-26T18:40:00+08:00",
                businessDate: today,
                source: "optional",
                isBreakthrough: false,
                version: 1
            ),
            ropeRecord(value: 120, breakthrough: false, id: "r-rope-a", at: "2026-12-26T18:10:00+08:00"),
            ropeRecord(value: 128, breakthrough: true, id: "r-rope", at: "2026-12-26T18:52:00+08:00"),
            ropeRecord(value: 128, breakthrough: true, id: "r-rope", at: "2026-12-26T18:52:00+08:00")
        ]
        guard case .ready(let model) = ShareCardPolicy.buildDaily(date: today, context: context) else {
            return XCTFail("expected daily card")
        }
        XCTAssertEqual(model.kind, .dailySummary)
        XCTAssertEqual(model.title, "今日打卡")
        XCTAssertEqual(model.progressCaption, "今天的小计划")
        XCTAssertEqual(model.progressValue, "3/3")
        XCTAssertEqual(model.items.map(\.name), ["钢琴", "跳绳", "舞蹈"])
        XCTAssertEqual(model.items[0].score.valueText, "25")
        XCTAssertEqual(model.items[1].score.valueText, "128")
        XCTAssertEqual(model.items[1].score.annotation, "最高单次")
        XCTAssertTrue(model.items[1].isBreakthrough)
        XCTAssertEqual(model.items[2].score.completionText, "已完成")
        XCTAssertEqual(model.summaryLayout, .twoToThree(count: 3))
        XCTAssertEqual(model.encouragement, "今天也有好好坚持呀！")
        XCTAssertTrue(ShareCardPolicy.privacyLeakProbe(model).isEmpty)
    }

    func testMinutesOnSameDayAreSummedAndCompletionMerged() {
        var context = sampleContext()
        context.planItems = []
        context.records = [
            pianoRecord(id: "p1", value: 10, at: "2026-12-26T10:00:00+08:00"),
            pianoRecord(id: "p2", value: 15, at: "2026-12-26T18:00:00+08:00")
        ]
        context.checkIn = ShareCardCheckInSnapshot(
            status: "unplanned",
            plannedCount: 0,
            completedCount: 0,
            streakDays: 1,
            serverConfirmed: true
        )
        guard case .ready(let model) = ShareCardPolicy.buildDaily(date: today, context: context) else {
            return XCTFail("expected daily card")
        }
        XCTAssertEqual(model.items.count, 1)
        XCTAssertEqual(model.items[0].score.valueText, "25")
        XCTAssertEqual(model.items[0].score.annotation, "共")
        XCTAssertEqual(model.progressCaption, "今天完成了 1 项")
        XCTAssertNil(model.progressValue)
        XCTAssertEqual(model.summaryLayout, .one)
    }

    func testSummaryBucketsAndOverflow() {
        XCTAssertEqual(ShareCardSummaryLayout.bucket(itemCount: 1), .one)
        XCTAssertEqual(ShareCardSummaryLayout.bucket(itemCount: 2), .twoToThree(count: 2))
        XCTAssertEqual(ShareCardSummaryLayout.bucket(itemCount: 3), .twoToThree(count: 3))
        XCTAssertEqual(ShareCardSummaryLayout.bucket(itemCount: 4), .fourToSix(count: 4))
        XCTAssertEqual(ShareCardSummaryLayout.bucket(itemCount: 6), .fourToSix(count: 6))
        XCTAssertEqual(ShareCardSummaryLayout.bucket(itemCount: 8), .sevenPlus(remaining: 2))

        var context = sampleContext()
        context.planItems = []
        for index in 1...7 {
            context.catalog.append(
                ShareCardCatalogType(
                    id: "custom-\(index)",
                    code: "custom",
                    name: "练习\(index)",
                    category: "custom",
                    iconKey: "star",
                    metricType: "count",
                    unit: "个",
                    pbEnabled: true,
                    isPreset: false,
                    isActive: true
                )
            )
        }
        context.records = (1...7).map { index in
            ShareCardRecordSnapshot(
                id: "c\(index)",
                activityTypeId: "custom-\(index)",
                value: index,
                unit: "个",
                completedAt: String(format: "2026-12-26T%02d:00:00+08:00", 10 + index),
                businessDate: today,
                source: "extra",
                isBreakthrough: false,
                version: 1
            )
        }
        let built = ShareCardPolicy.buildDaily(date: today, context: context)
        guard case .ready(let model) = built else {
            return XCTFail("expected overflow card, got \(built)")
        }
        XCTAssertEqual(model.items.count, 6)
        XCTAssertEqual(model.overflowCaption, "还有 1 项已完成")
        XCTAssertEqual(model.summaryLayout, .sevenPlus(remaining: 1))
    }

    func testHistoricalSummaryUsesDailyCopyAndDoesNotShowZeroOverZero() {
        var context = sampleContext()
        let history = BusinessDate(iso: "2026-12-22")!
        context.records = [
            ShareCardRecordSnapshot(
                id: "r-old",
                activityTypeId: "rope",
                value: 90,
                unit: "个",
                completedAt: "2026-12-22T18:00:00+08:00",
                businessDate: history,
                source: "extra",
                isBreakthrough: false,
                version: 1
            )
        ]
        context.planItems = []
        context.checkIn = ShareCardCheckInSnapshot(
            status: "rest",
            plannedCount: 0,
            completedCount: 0,
            streakDays: 2,
            serverConfirmed: true
        )
        guard case .ready(let model) = ShareCardPolicy.buildDaily(date: history, context: context) else {
            return XCTFail("expected historical summary")
        }
        XCTAssertEqual(model.title, "当日打卡")
        XCTAssertEqual(model.progressCaption, "当日完成了 1 项")
        XCTAssertNil(model.progressValue)
        XCTAssertEqual(model.encouragement, "一点一点，变得更棒！")
        XCTAssertFalse((model.progressCaption ?? "").contains("0/0"))
    }

    func testIncompleteSummaryAndEmptySummaryAreRejected() {
        var context = sampleContext()
        context.summaryDataComplete = false
        XCTAssertEqual(
            ShareCardPolicy.buildDaily(date: today, context: context),
            .unavailable(.summaryIncomplete)
        )
        context.summaryDataComplete = true
        context.records = []
        context.planItems = []
        XCTAssertEqual(
            ShareCardPolicy.buildDaily(date: today, context: context),
            .unavailable(.summaryEmpty)
        )
    }

    func testPrivacyFiltersLearningInactiveUnsafeAndDeleted() {
        var context = sampleContext()
        context.catalog.append(
            ShareCardCatalogType(
                id: "math",
                code: "math",
                name: "数学",
                category: "learning",
                iconKey: "book",
                metricType: "learning",
                unit: nil,
                pbEnabled: false,
                isPreset: true,
                isActive: true
            )
        )
        context.records = [
            ShareCardRecordSnapshot(
                id: "r-math",
                activityTypeId: "math",
                value: 1,
                unit: nil,
                completedAt: "2026-12-26T18:00:00+08:00",
                businessDate: today,
                source: "plan",
                isBreakthrough: false,
                version: 1
            )
        ]
        XCTAssertEqual(
            ShareCardPolicy.buildSingle(recordId: "r-math", context: context),
            .unavailable(.typeOutOfScope)
        )

        context.catalog = [
            ShareCardCatalogType(
                id: "custom-off",
                code: "custom",
                name: "书法",
                category: "custom",
                iconKey: "brush",
                metricType: "minutes",
                unit: "分钟",
                pbEnabled: true,
                isPreset: false,
                isActive: false
            )
        ]
        context.records = [
            ShareCardRecordSnapshot(
                id: "r-off",
                activityTypeId: "custom-off",
                value: 12,
                unit: "分钟",
                completedAt: "2026-12-26T18:00:00+08:00",
                businessDate: today,
                source: "extra",
                isBreakthrough: false,
                version: 1
            )
        ]
        XCTAssertEqual(
            ShareCardPolicy.buildSingle(recordId: "r-off", context: context),
            .unavailable(.typeInactive)
        )
        XCTAssertFalse(
            ShareCardPolicy.canOfferSingleEntry(record: context.records[0], catalog: context.catalog)
        )

        XCTAssertFalse(ShareCardPolicy.isPublicNameSafe("三年级二班"))
        XCTAssertFalse(ShareCardPolicy.isPublicNameSafe("https://example.com"))
        XCTAssertFalse(ShareCardPolicy.isPublicNameSafe("数学练习"))
        XCTAssertTrue(ShareCardPolicy.isPublicNameSafe("书法"))

        var deleted = sampleContext()
        deleted.records[0].isDeleted = true
        XCTAssertEqual(
            ShareCardPolicy.buildSingle(recordId: "r-piano", context: deleted),
            .unavailable(.recordDeleted)
        )
    }

    func testUnknownIconFallsBackToStarAndCustomNameUsesSavedPublicName() {
        var context = sampleContext()
        context.catalog.append(
            ShareCardCatalogType(
                id: "custom-1",
                code: "custom",
                name: "书法",
                category: "custom",
                iconKey: "unknown-remote",
                metricType: "minutes",
                unit: "分钟",
                pbEnabled: true,
                isPreset: false,
                isActive: true
            )
        )
        context.records = [
            ShareCardRecordSnapshot(
                id: "r-custom",
                activityTypeId: "custom-1",
                name: "不该上图的草稿名",
                value: 18,
                unit: "分钟",
                completedAt: "2026-12-26T18:00:00+08:00",
                businessDate: today,
                source: "extra",
                isBreakthrough: false,
                version: 1
            )
        ]
        guard case .ready(let model) = ShareCardPolicy.buildSingle(recordId: "r-custom", context: context) else {
            return XCTFail("expected custom card")
        }
        XCTAssertEqual(model.primaryName, "书法")
        XCTAssertEqual(model.heroIllustration, .star)
        XCTAssertEqual(ShareCardPolicy.illustration(code: "custom", iconKey: "brush", hero: false), .brush)
        XCTAssertEqual(ShareCardPolicy.illustration(code: "juggling", iconKey: "soccer", hero: true), .juggling)
    }

    func testEnglishDailyAndReadingShareCardsStayPublicWhileLearningStaysBlocked() {
        XCTAssertTrue(ShareCardPolicy.allowedPresetCodes.contains("english_daily"))
        XCTAssertTrue(ShareCardPolicy.allowedPresetCodes.contains("reading"))
        XCTAssertTrue(ShareCardPolicy.allowedIconKeys.contains("english_daily"))
        XCTAssertTrue(ShareCardPolicy.allowedIconKeys.contains("reading"))
        XCTAssertEqual(ShareCardPolicy.illustration(code: "english_daily", iconKey: "english_daily", hero: true), .englishDaily)
        XCTAssertEqual(ShareCardPolicy.illustration(code: "reading", iconKey: "reading", hero: false), .reading)
        XCTAssertEqual(ShareCardPolicy.illustration(code: "custom", iconKey: "unknown-remote", hero: false), .star)
        XCTAssertTrue(ShareCardPolicy.isPublicNameSafe("英语"))
        XCTAssertTrue(ShareCardPolicy.isPublicNameSafe("阅读"))
        XCTAssertFalse(ShareCardPolicy.isPublicNameSafe("英文"))
        XCTAssertFalse(ShareCardPolicy.isPublicNameSafe("数学"))
        XCTAssertFalse(ShareCardPolicy.isPublicNameSafe("英语跟读"))

        var context = sampleContext()
        context.catalog.append(contentsOf: [
            ShareCardCatalogType(id: "english-daily", code: "english_daily", name: "英语", category: "interest", iconKey: "english_daily", metricType: "minutes", unit: "分钟", pbEnabled: true, isPreset: true, isActive: true),
            ShareCardCatalogType(id: "reading", code: "reading", name: "阅读", category: "interest", iconKey: "reading", metricType: "minutes", unit: "分钟", pbEnabled: true, isPreset: true, isActive: true),
            ShareCardCatalogType(id: "english", code: "english", name: "英文", category: "learning", iconKey: "book", metricType: "learning", unit: nil, pbEnabled: false, isPreset: true, isActive: true)
        ])
        context.records = [
            ShareCardRecordSnapshot(
                id: "r-english-daily",
                activityTypeId: "english-daily",
                value: 20,
                unit: "分钟",
                completedAt: "2026-12-26T18:00:00+08:00",
                businessDate: today,
                source: "plan",
                isBreakthrough: false,
                version: 1
            )
        ]
        guard case .ready(let single) = ShareCardPolicy.buildSingle(recordId: "r-english-daily", context: context) else {
            return XCTFail("ordinary 英语 should render")
        }
        XCTAssertEqual(single.primaryName, "英语")
        XCTAssertEqual(single.primaryScore?.valueText, "20")
        XCTAssertEqual(single.primaryScore?.unitText, "分钟")
        XCTAssertEqual(single.heroIllustration, .englishDaily)
        XCTAssertTrue(ShareCardPolicy.privacyLeakProbe(single).isEmpty)

        context.records = [
            ShareCardRecordSnapshot(
                id: "r-reading",
                activityTypeId: "reading",
                value: 40,
                unit: "分钟",
                completedAt: "2026-12-26T18:20:00+08:00",
                businessDate: today,
                source: "plan",
                isBreakthrough: true,
                version: 1
            )
        ]
        context.pbOutcome = "breakthrough"
        context.breakthroughs = [
            ShareCardBreakthroughSnapshot(
                recordId: "r-reading",
                activityTypeId: "reading",
                unit: "分钟",
                previousValue: 30,
                newValue: 40,
                delta: 10
            )
        ]
        guard case .ready(let pb) = ShareCardPolicy.buildSingle(recordId: "r-reading", context: context) else {
            return XCTFail("阅读 PB card should render")
        }
        XCTAssertEqual(pb.kind, .singlePB)
        XCTAssertEqual(pb.primaryName, "阅读")
        XCTAssertTrue(pb.showsPBBadge)
        XCTAssertEqual(pb.pbDeltaCaption, "比上次最佳多 10 分钟")
        XCTAssertEqual(pb.heroIllustration, .reading)

        context.planItems = [
            ShareCardPlanItemSnapshot(activityTypeId: "english-daily", code: "english_daily", name: "英语", status: "completed", source: .mandatory),
            ShareCardPlanItemSnapshot(activityTypeId: "reading", code: "reading", name: "阅读", status: "completed", source: .mandatory)
        ]
        context.records = [
            ShareCardRecordSnapshot(id: "e1", activityTypeId: "english-daily", value: 20, unit: "分钟", completedAt: "2026-12-26T10:00:00+08:00", businessDate: today, source: "plan", isBreakthrough: false, version: 1),
            ShareCardRecordSnapshot(id: "e2", activityTypeId: "english-daily", value: 15, unit: "分钟", completedAt: "2026-12-26T18:00:00+08:00", businessDate: today, source: "extra", isBreakthrough: false, version: 1),
            ShareCardRecordSnapshot(id: "rd1", activityTypeId: "reading", value: 30, unit: "分钟", completedAt: "2026-12-26T19:00:00+08:00", businessDate: today, source: "plan", isBreakthrough: false, version: 1)
        ]
        context.checkIn = ShareCardCheckInSnapshot(status: "completed", plannedCount: 2, completedCount: 2, streakDays: 3, serverConfirmed: true)
        guard case .ready(let daily) = ShareCardPolicy.buildDaily(date: today, context: context) else {
            return XCTFail("daily summary should include 英语 and 阅读")
        }
        XCTAssertEqual(daily.items.map(\.name), ["英语", "阅读"])
        XCTAssertEqual(daily.items[0].score.valueText, "35")
        XCTAssertEqual(daily.items[0].score.annotation, "共")
        XCTAssertEqual(daily.items[0].illustration, .englishDaily)
        XCTAssertEqual(daily.items[1].score.valueText, "30")
        XCTAssertEqual(daily.items[1].illustration, .reading)
        XCTAssertFalse(daily.items[0].isBreakthrough)
        XCTAssertTrue(ShareCardPolicy.privacyLeakProbe(daily).isEmpty)

        context.records = [
            ShareCardRecordSnapshot(
                id: "r-follow",
                activityTypeId: "english",
                value: 5,
                unit: nil,
                completedAt: "2026-12-26T18:00:00+08:00",
                businessDate: today,
                source: "plan",
                isBreakthrough: false,
                version: 1
            )
        ]
        XCTAssertEqual(
            ShareCardPolicy.buildSingle(recordId: "r-follow", context: context),
            .unavailable(.typeOutOfScope)
        )
        XCTAssertFalse(ShareCardPolicy.canOfferSingleEntry(record: context.records[0], catalog: context.catalog))
    }

    func testLatestVersionWinsAndPlanCompletePromptIsOncePerDay() {
        let older = pianoRecord()
        var newer = older
        newer.version = 2
        newer.value = 30
        let deduped = ShareCardPolicy.deduplicated([older, newer])
        XCTAssertEqual(deduped.count, 1)
        XCTAssertEqual(deduped[0].value, 30)

        XCTAssertTrue(
            ShareCardPolicy.shouldShowPlanCompletePrompt(
                plannedCount: 3,
                status: "completed",
                serverConfirmed: true,
                alreadyPrompted: false,
                planState: "planned"
            )
        )
        XCTAssertFalse(
            ShareCardPolicy.shouldShowPlanCompletePrompt(
                plannedCount: 3,
                status: "completed",
                serverConfirmed: true,
                alreadyPrompted: true,
                planState: "planned"
            )
        )
        XCTAssertFalse(
            ShareCardPolicy.shouldShowPlanCompletePrompt(
                plannedCount: 3,
                status: "completed",
                serverConfirmed: false,
                alreadyPrompted: false,
                planState: "planned"
            )
        )
        XCTAssertFalse(
            ShareCardPolicy.shouldShowPlanCompletePrompt(
                plannedCount: 0,
                status: "completed",
                serverConfirmed: true,
                alreadyPrompted: false,
                planState: "rest"
            )
        )
        XCTAssertEqual(ShareCardPolicy.promptStorageKey(businessDate: today), "shareCard.planCompletePrompt.2026-12-26")
        XCTAssertTrue(
            ShareCardPolicy.shouldKeepPlanCompleteBackfill(
                plannedCount: 3,
                status: "completed",
                serverConfirmed: true
            )
        )
    }

    func testLatestShareButtonOnlyOnSavedLatestRow() {
        let first = pianoRecord()
        let latest = ropeRecord(value: 128, breakthrough: false)
        let catalog = sampleContext().catalog
        let latestId = ShareCardPolicy.latestRecordId(in: [first, latest])
        XCTAssertEqual(latestId, "r-rope")
        XCTAssertTrue(ShareCardPolicy.showsPersistentShareButton(record: latest, latestId: latestId, catalog: catalog))
        XCTAssertFalse(ShareCardPolicy.showsPersistentShareButton(record: first, latestId: latestId, catalog: catalog))
    }

    func testDTOAdaptersDropPrivateFieldsByConstruction() {
        let dto = ActivityRecordDTO(
            id: "r1",
            activityTypeId: "rope",
            name: "跳绳",
            value: 86,
            unit: "个",
            completedAt: "2026-12-26T18:00:00+08:00",
            businessDate: today,
            source: "extra",
            isBreakthrough: false,
            version: 1
        )
        let snapshot = ShareCardPolicy.recordSnapshot(from: dto)
        XCTAssertEqual(snapshot.id, "r1")
        XCTAssertEqual(snapshot.confirmation, .confirmed)
        let pending = ShareCardPolicy.localPendingRecord(
            localId: "local-9",
            activityTypeId: "rope",
            name: "跳绳",
            value: 86,
            unit: "个",
            completedAt: "2026-12-26T18:00:00+08:00",
            businessDate: today,
            source: "extra"
        )
        XCTAssertEqual(pending.confirmation, .offlinePending)
        XCTAssertFalse(pending.isBreakthrough)
    }

    func testFiveDigitScoreAndCompactDeltaCopy() {
        var context = sampleContext()
        context.records = [ropeRecord(value: 12345, breakthrough: false)]
        guard case .ready(let model) = ShareCardPolicy.buildSingle(recordId: "r-rope", context: context) else {
            return XCTFail("expected card")
        }
        XCTAssertEqual(model.primaryScore?.valueText, "12345")
        XCTAssertEqual(ShareCardPolicy.compactDeltaCaption(delta: 8, unit: "个"), "+8 个")
    }

    // MARK: - Fixtures

    private func sampleContext() -> ShareCardBuildContext {
        ShareCardBuildContext(
            today: today,
            catalog: [
                ShareCardCatalogType(id: "piano", code: "piano", name: "钢琴", category: "interest", iconKey: "piano", metricType: "minutes", unit: "分钟", pbEnabled: true, isPreset: true, isActive: true),
                ShareCardCatalogType(id: "dance", code: "dance", name: "舞蹈", category: "interest", iconKey: "dance", metricType: "completion", unit: nil, pbEnabled: false, isPreset: true, isActive: true),
                ShareCardCatalogType(id: "rope", code: "rope", name: "跳绳", category: "sport", iconKey: "rope", metricType: "count", unit: "个", pbEnabled: true, isPreset: true, isActive: true),
                ShareCardCatalogType(id: "juggling", code: "juggling", name: "颠球", category: "sport", iconKey: "soccer", metricType: "count", unit: "个", pbEnabled: true, isPreset: true, isActive: true)
            ],
            records: [pianoRecord()],
            checkIn: ShareCardCheckInSnapshot(
                status: "completed",
                plannedCount: 3,
                completedCount: 3,
                streakDays: 5,
                serverConfirmed: true
            ),
            planItems: [
                ShareCardPlanItemSnapshot(activityTypeId: "piano", code: "piano", name: "钢琴", status: "completed", source: .mandatory),
                ShareCardPlanItemSnapshot(activityTypeId: "dance", code: "dance", name: "舞蹈", status: "completed", source: .optional),
                ShareCardPlanItemSnapshot(activityTypeId: "rope", code: "rope", name: "跳绳", status: "completed", source: .mandatory)
            ]
        )
    }

    private func pianoRecord(id: String = "r-piano", value: Int = 25, at: String = "2026-12-26T18:28:00+08:00") -> ShareCardRecordSnapshot {
        ShareCardRecordSnapshot(
            id: id,
            activityTypeId: "piano",
            value: value,
            unit: "分钟",
            completedAt: at,
            businessDate: today,
            source: "plan",
            isBreakthrough: false,
            version: 1
        )
    }

    private func ropeRecord(
        value: Int,
        breakthrough: Bool,
        id: String = "r-rope",
        at: String = "2026-12-26T18:52:00+08:00"
    ) -> ShareCardRecordSnapshot {
        ShareCardRecordSnapshot(
            id: id,
            activityTypeId: "rope",
            value: value,
            unit: "个",
            completedAt: at,
            businessDate: today,
            source: "plan",
            isBreakthrough: breakthrough,
            version: 1
        )
    }
}
