import Algorithms
import Domain
import Wire
import XCTest

final class MVPCheckinPolicyTests: XCTestCase {
    func testLearningDisabledByDefaultAndGuardsSubjectRoutes() {
        XCTAssertFalse(FeatureFlags.learningEnabled)
        let blocked: [AppRoute] = [
            .wrongBook,
            .wrongBookDetail(id: "m1"),
            .mathEntry,
            .mathTutor(sessionId: "s1"),
            .mathPractice(variantId: "v1", challengeId: nil),
            .englishEntry,
            .englishPractice(sessionId: "e1"),
            .capture(subject: .math),
            .dailyChallenge,
            .dailyChallengeItem(id: "c1")
        ]
        for route in blocked {
            XCTAssertEqual(LearningRouteGuard.resolved(route), .home, "\(route)")
        }
        XCTAssertEqual(LearningRouteGuard.resolved(.recordPicker), .recordPicker)
        XCTAssertEqual(LearningRouteGuard.resolved(.growthCalendar), .growthCalendar)
        XCTAssertEqual(HomeEntry.englishStart.resolvedDestination, .home)
        XCTAssertEqual(HomeEntry.englishBottom.resolvedDestination, .home)
        XCTAssertEqual(HomeEntry.mathBottom.resolvedDestination, .home)
        XCTAssertEqual(HomeEntry.challenge.resolvedDestination, .home)
        XCTAssertEqual(HomeEntry.recordBottom.resolvedDestination, .recordPicker)
        XCTAssertEqual(
            LearningRouteGuard.sanitizedPath([.weeklyPlan, .mathEntry, .recordPicker]),
            [.weeklyPlan, .recordPicker]
        )
        XCTAssertTrue(LearningRouteGuard.isLearningOverlay(.mathSwitchConfirm))
        XCTAssertTrue(LearningRouteGuard.shouldSkipLearningRequests())
        XCTAssertTrue(LearningRouteGuard.isLearningRequestPath("/math/sessions"))
        XCTAssertTrue(LearningRouteGuard.isLearningRequestPath("/english/phrases"))
        XCTAssertTrue(LearningRouteGuard.isLearningRequestPath("/recognitions/r1"))
        XCTAssertTrue(LearningRouteGuard.isLearningRequestPath("/daily-challenges"))
        XCTAssertFalse(LearningRouteGuard.isLearningRequestPath("/activity-records"))
        XCTAssertEqual(LearningRouteGuard.resolved(.mathEntry, learningEnabled: true), .mathEntry)
    }

    func testOldCacheLearningTypesAreFilteredWhenClosed() {
        let types = [
            sampleType(id: "piano", code: "piano", name: "钢琴", category: "interest", metric: "minutes"),
            sampleType(id: "math", code: "math", name: "数学", category: "learning", metric: "learning"),
            sampleType(id: "english", code: "english", name: "英文", category: "learning", metric: "learning"),
            sampleType(id: "custom-1", code: "custom", name: "书法", category: "custom", metric: "minutes", active: false)
        ]
        XCTAssertEqual(ActivityVisibilityPolicy.visibleTypes(types).map(\.id), ["piano", "custom-1"])
        XCTAssertEqual(ActivityVisibilityPolicy.selectablePlanTypes(types).map(\.id), ["piano"])
        XCTAssertEqual(ActivityTypePolicy.recordableTypes(types).map(\.code), ["piano"])
        XCTAssertEqual(ActivityVisibilityPolicy.visibleTypes(types, learningEnabled: true).count, 4)

        let homeItems = [
            HomePlanItemDTO(planItemId: "p1", activityTypeId: "piano", code: "piano", name: "钢琴", status: "pending", explained: false, completedLater: false),
            HomePlanItemDTO(planItemId: "p2", activityTypeId: "math", code: "math", name: "数学", status: "pending", explained: false, completedLater: false)
        ]
        XCTAssertEqual(ActivityVisibilityPolicy.visibleHomeItems(homeItems).map(\.code), ["piano"])
    }

    func testTodayLastRecordPersonalBestToastAndDedupe() {
        XCTAssertEqual(RecordPresentationPolicy.pickerSubtitle(code: "rope", metricType: "count", unit: "个"), "记连续跳了多少个")
        XCTAssertEqual(RecordPresentationPolicy.pickerSubtitle(code: "juggling", metricType: "count", unit: "个"), "记连续颠了多少个")
        XCTAssertEqual(RecordPresentationPolicy.pickerSubtitle(code: "piano", metricType: "minutes", unit: "分钟"), "记练习了多少分钟")
        XCTAssertEqual(RecordPresentationPolicy.pickerSubtitle(code: "english_daily", metricType: "minutes", unit: "分钟"), "记今天学了多少分钟")
        XCTAssertEqual(RecordPresentationPolicy.pickerSubtitle(code: "reading", metricType: "minutes", unit: "分钟"), "记今天读了多少分钟")
        XCTAssertEqual(RecordPresentationPolicy.pickerSubtitle(code: "custom", metricType: "count", unit: "次"), "记连续做了多少次")
        XCTAssertEqual(RecordPresentationPolicy.pickerSubtitle(code: "custom", metricType: "completion", unit: nil), "完成后点一下确认")
        XCTAssertEqual(RecordPresentationPolicy.emptyTodayCopy, "今天还没记录，挑一项开始吧")

        let older = sampleRecord(id: "r1", type: "rope", value: 80, unit: "个", at: "2026-12-24T18:00:00+08:00", date: "2026-12-24")
        let newer = sampleRecord(id: "r2", type: "rope", value: 86, unit: "个", at: "2026-12-25T18:52:00+08:00", date: "2026-12-25")
        let other = sampleRecord(id: "r3", type: "piano", value: 25, unit: "分钟", at: "2026-12-26T18:10:00+08:00", date: "2026-12-26")
        let latest = RecordPresentationPolicy.latestRecord([older, other, newer], activityTypeId: "rope")
        XCTAssertEqual(latest?.id, "r2")
        XCTAssertEqual(
            RecordPresentationPolicy.lastRecordCaption(record: latest, metricType: "count"),
            "86 个 · 12-25"
        )
        XCTAssertEqual(
            RecordPresentationPolicy.lastRecordCaption(record: nil, metricType: "count"),
            "暂无"
        )

        let bests = [
            PersonalBestItemDTO(activityTypeId: "rope", name: "跳绳", unit: "个", bestValue: 120, achievedAt: nil, recordId: "r9", recentEvents: nil),
            PersonalBestItemDTO(activityTypeId: "piano", name: "钢琴", unit: "分钟", bestValue: 40, achievedAt: nil, recordId: "r8", recentEvents: nil)
        ]
        let matched = RecordPresentationPolicy.matchingPersonalBest(bests, activityTypeId: "rope")
        XCTAssertEqual(matched?.bestValue, 120)
        XCTAssertEqual(RecordPresentationPolicy.personalBestCaption(best: matched, pbEnabled: true), "120 个")
        XCTAssertNil(RecordPresentationPolicy.personalBestCaption(best: matched, pbEnabled: false))

        XCTAssertEqual(
            RecordPresentationPolicy.successToast(name: "跳绳", value: 86, unit: "个", metricType: "count"),
            "已记好啦！跳绳 86个"
        )
        XCTAssertEqual(
            RecordPresentationPolicy.successToast(name: "整理书包", value: nil, unit: nil, metricType: "completion"),
            "已记好啦！整理书包"
        )
        XCTAssertTrue(RecordPresentationPolicy.shouldShowSuccessToast(pbOutcome: "baseline"))
        XCTAssertTrue(RecordPresentationPolicy.shouldShowSuccessToast(pbOutcome: "normal"))
        XCTAssertFalse(RecordPresentationPolicy.shouldShowSuccessToast(pbOutcome: "breakthrough"))

        let duplicated = RecordPresentationPolicy.deduplicated([newer, newer, older])
        XCTAssertEqual(duplicated.map(\.id), ["r2", "r1"])
        let upserted = RecordPresentationPolicy.upserting([older], record: newer)
        XCTAssertEqual(Set(upserted.map(\.id)), Set(["r1", "r2"]))
        let replaced = RecordPresentationPolicy.upserting(upserted, record: newer)
        XCTAssertEqual(replaced.filter { $0.id == "r2" }.count, 1)
    }

    func testRecordFooterMetricsCaptionsDropDuplicatedPrefixes() {
        let minutes = sampleRecord(
            id: "r-min",
            type: "piano",
            value: 20,
            unit: "分钟",
            at: "2026-12-27T18:00:00+08:00",
            date: "2026-12-27"
        )
        XCTAssertEqual(
            RecordPresentationPolicy.lastRecordCaption(record: minutes, metricType: "minutes"),
            "20 分钟 · 12-27"
        )
        XCTAssertEqual(
            RecordPresentationPolicy.lastRecordCaption(record: nil, metricType: "minutes"),
            RecordPresentationPolicy.emptyMetricCopy
        )
        XCTAssertEqual(RecordPresentationPolicy.emptyMetricCopy, "暂无")

        let pianoBest = PersonalBestItemDTO(
            activityTypeId: "piano",
            name: "钢琴",
            unit: "分钟",
            bestValue: 20,
            achievedAt: nil,
            recordId: "r-min",
            recentEvents: nil
        )
        XCTAssertEqual(
            RecordPresentationPolicy.personalBestCaption(best: pianoBest, pbEnabled: true),
            "20 分钟"
        )
        XCTAssertEqual(
            RecordPresentationPolicy.personalBestCaption(best: nil, pbEnabled: true),
            "暂无"
        )
        XCTAssertEqual(
            RecordPresentationPolicy.personalBestCaption(
                best: PersonalBestItemDTO(
                    activityTypeId: "piano",
                    name: "钢琴",
                    unit: "分钟",
                    bestValue: nil,
                    achievedAt: nil,
                    recordId: nil,
                    recentEvents: nil
                ),
                pbEnabled: true
            ),
            "暂无"
        )
        XCTAssertEqual(RecordPresentationPolicy.footerCompletedAtCopy, "今天")
    }

    func testMutePersistenceAndPlaybackPolicy() {
        XCTAssertEqual(MutePlaybackPolicy.accessibilityIdentifier, "settings.mute.toggle")
        XCTAssertFalse(MutePlaybackPolicy.persistedValue(stored: nil))
        XCTAssertTrue(MutePlaybackPolicy.persistedValue(stored: true))
        XCTAssertFalse(MutePlaybackPolicy.allowsAutoPlay(isMuted: true))
        XCTAssertTrue(MutePlaybackPolicy.allowsAutoPlay(isMuted: false))
        XCTAssertTrue(MutePlaybackPolicy.allowsManualPlay(isMuted: true))
        XCTAssertTrue(MutePlaybackPolicy.toggled(false))
        XCTAssertFalse(
            AutoPlayPolicy.shouldAutoPlayDailyGreeting(
                businessDate: "2026-12-26",
                dadNote: nil,
                state: .empty(date: "2026-12-26"),
                environment: AutoPlayEnvironment(isMuted: true)
            )
        )
        XCTAssertFalse(
            AutoPlayPolicy.shouldAutoPlayPersonalBest(
                eventId: "evt-1",
                businessDate: "2026-12-26",
                state: .empty(date: "2026-12-26"),
                environment: AutoPlayEnvironment(isMuted: true)
            )
        )
    }

    func testHomeAndCheckInDecodeNullLearningSummaries() throws {
        let homeJSON = """
        {
          "businessDate":"2026-12-26",
          "greeting":{"date":"2026-12-26","greetingText":"放学啦","quoteText":"慢慢来","quoteAuthor":"爸爸","funnyTwist":"先喝口水","source":"FALLBACK_BANK"},
          "dadNote":null,
          "plan":{"state":"planned","mandatory":[{"planItemId":"p1","activityTypeId":"piano","code":"piano","name":"钢琴","status":"pending","explained":false,"completedLater":false}],"optional":[]},
          "checkIn":{"status":"pending","plannedCount":1,"completedCount":0,"checkedInAt":null,"streakDays":1,"version":1},
          "optionalAssignment":null,
          "incompleteReasons":[],
          "challenge":null,
          "resume":null,
          "mathSummary":null,
          "englishSummary":null
        }
        """.data(using: .utf8)!
        let home = try JSONDecoder().decode(HomeDTO.self, from: homeJSON)
        XCTAssertNil(home.challenge)
        XCTAssertNil(home.mathSummary)
        XCTAssertEqual(home.plan.mandatory.first?.name, "钢琴")

        let detailJSON = """
        {
          "businessDate":"2026-12-26",
          "checkIn":{"status":"rest","plannedCount":0,"completedCount":0},
          "mandatory":[],
          "optional":[],
          "activities":[],
          "challenge":null,
          "dadNote":null,
          "mathSummary":null,
          "englishSummary":null,
          "challengeSummary":null
        }
        """.data(using: .utf8)!
        let detail = try JSONDecoder().decode(CheckInDetailDTO.self, from: detailJSON)
        XCTAssertNil(detail.challenge)
        XCTAssertNil(detail.mathSummary)
        XCTAssertNil(detail.englishSummary)
        XCTAssertEqual(detail.checkIn.status, "rest")
    }

    func testSpeechAndCameraStayOffWhenLearningDisabled() {
        XCTAssertEqual(SpeechProbePolicy.localesToProbe(), ["zh-CN"])
        XCTAssertFalse(SpeechProbePolicy.shouldProbeEnglish())
        XCTAssertFalse(CameraPermissionPolicy.showsCameraPermissionUI())
        XCTAssertFalse(CameraPermissionPolicy.shouldRequestCameraOnLaunch())
        XCTAssertEqual(SpeechProbePolicy.localesToProbe(learningEnabled: true), ["zh-CN", "en-US"])
    }

    func testRestDayHidesIncompleteEntryEvenIfItemsRemain() {
        let leftover = [
            IncompletePlanItemState(planItemId: "p1", name: "钢琴", status: "pending", explained: false)
        ]
        XCTAssertFalse(
            IncompleteReasonPolicy.shouldShowHomeEntry(planState: "rest", mandatory: leftover, optional: [])
        )
        XCTAssertTrue(
            IncompleteReasonPolicy.shouldShowHomeEntry(planState: "planned", mandatory: leftover, optional: [])
        )
    }

    private func sampleType(
        id: String,
        code: String,
        name: String,
        category: String,
        metric: String,
        active: Bool = true
    ) -> ActivityTypeDTO {
        ActivityTypeDTO(
            id: id,
            code: code,
            name: name,
            category: category,
            iconKey: code,
            metricType: metric,
            unit: metric == "minutes" ? "分钟" : "个",
            pbEnabled: metric != "learning",
            softLimit: nil,
            hardLimit: nil,
            isPreset: code != "custom",
            isActive: active,
            version: 1
        )
    }

    private func sampleRecord(
        id: String,
        type: String,
        value: Int,
        unit: String,
        at: String,
        date: String
    ) -> ActivityRecordDTO {
        ActivityRecordDTO(
            id: id,
            activityTypeId: type,
            name: nil,
            value: value,
            unit: unit,
            completedAt: at,
            businessDate: BusinessDate(iso: date)!,
            source: "extra",
            isBreakthrough: false,
            version: 1
        )
    }
}
