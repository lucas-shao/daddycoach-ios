import Algorithms
import Domain
import Wire
import XCTest

final class HomeV6AndEditPolicyTests: XCTestCase {
    func testHomeIncompleteReasonDTODecodesOptionalEchoFieldsAndLegacyPayload() throws {
        let modern = """
        {"id":"r1","targetItemIds":["p-rd"],"status":"active","version":2,"transcript":"今天下课晚了","reasonTag":"late_class","hasVoice":true,"durationSec":8.4,"contentDeleted":false}
        """.data(using: .utf8)!
        let dto = try JSONDecoder().decode(HomeIncompleteReasonDTO.self, from: modern)
        XCTAssertEqual(dto.transcript, "今天下课晚了")
        XCTAssertEqual(dto.reasonTag, "late_class")
        XCTAssertEqual(dto.hasVoice, true)
        XCTAssertEqual(dto.durationSec, 8.4)
        XCTAssertEqual(dto.contentDeleted, false)
        XCTAssertEqual(IncompleteReasonPolicy.displayReason(dto), "今天下课晚了")
        XCTAssertEqual(IncompleteReasonPolicy.submittedBannerCopy(dto), "已告诉爸爸：今天下课晚了")

        let legacy = """
        {"id":"r0","targetItemIds":["p1"],"status":"active","version":1}
        """.data(using: .utf8)!
        let old = try JSONDecoder().decode(HomeIncompleteReasonDTO.self, from: legacy)
        XCTAssertNil(old.transcript)
        XCTAssertNil(old.reasonTag)
        XCTAssertNil(old.hasVoice)
        XCTAssertNil(old.contentDeleted)
        XCTAssertEqual(old.version, 1)
    }

    func testDeletedIncompleteReasonHidesOriginalContentFromCardPrefillAndCache() throws {
        let json = """
        {"id":"r2","targetItemIds":["p-rd"],"status":"active","version":3,"transcript":"今天去同学家玩了","reasonTag":"tired","hasVoice":true,"durationSec":12,"contentDeleted":true}
        """.data(using: .utf8)!
        let dto = try JSONDecoder().decode(HomeIncompleteReasonDTO.self, from: json)
        let sanitized = dto.sanitizedForDisplay
        XCTAssertNil(sanitized.transcript)
        XCTAssertNil(sanitized.reasonTag)
        XCTAssertEqual(sanitized.hasVoice, false)
        XCTAssertNil(sanitized.durationSec)
        XCTAssertEqual(IncompleteReasonPolicy.displayReason(dto), "内容已删除")
        XCTAssertFalse(IncompleteReasonPolicy.submittedBannerCopy(dto).contains("同学家"))
        XCTAssertFalse(IncompleteReasonPolicy.submittedBannerCopy(sanitized).contains("有点累"))
    }

    func testIncompleteReasonHomeVisibilityAndPatchTransition() {
        let unfinished = [
            IncompletePlanItemState(planItemId: "p1", name: "英语", status: "completed", explained: false),
            IncompletePlanItemState(planItemId: "p2", name: "阅读", status: "pending", explained: false)
        ]
        XCTAssertTrue(IncompleteReasonPolicy.shouldShowHomeEntry(planState: "planned", items: unfinished))
        XCTAssertFalse(
            IncompleteReasonPolicy.shouldShowExplainedCard(planState: "planned", items: unfinished, reasons: [])
        )

        let partial = [
            IncompletePlanItemState(planItemId: "p1", name: "英语", status: "pending", explained: true),
            IncompletePlanItemState(planItemId: "p2", name: "阅读", status: "pending", explained: false)
        ]
        let reason = HomeIncompleteReasonDTO(id: "reason-1", targetItemIds: ["p1"], status: "active", version: 1, transcript: "作业多")
        XCTAssertTrue(IncompleteReasonPolicy.shouldShowHomeEntry(planState: "planned", items: partial))
        XCTAssertTrue(IncompleteReasonPolicy.shouldShowExplainedCard(planState: "planned", items: partial, reasons: [reason]))

        let allExplained = [
            IncompletePlanItemState(planItemId: "p2", name: "阅读", status: "pending", explained: true)
        ]
        XCTAssertFalse(IncompleteReasonPolicy.shouldShowHomeEntry(planState: "planned", items: allExplained))
        XCTAssertTrue(IncompleteReasonPolicy.shouldShowExplainedCard(planState: "planned", items: allExplained, reasons: [reason]))

        XCTAssertFalse(HomeV6Policy.showsIncompleteReasonArea(planState: "rest", plannedCount: 0, unfinishedCount: 0))
        XCTAssertFalse(HomeV6Policy.showsIncompleteReasonArea(planState: "unplanned", plannedCount: 0, unfinishedCount: 0))
        XCTAssertFalse(HomeV6Policy.showsIncompleteReasonArea(planState: "planned", plannedCount: 2, unfinishedCount: 0))
        XCTAssertTrue(HomeV6Policy.showsIncompleteReasonArea(planState: "planned", plannedCount: 4, unfinishedCount: 1))

        XCTAssertEqual(IncompleteReasonPolicy.mutationKind(existingActiveId: nil), .create)
        XCTAssertEqual(IncompleteReasonPolicy.mutationKind(existingActiveId: "reason-1"), .patch(id: "reason-1"))
        XCTAssertTrue(IncompleteReasonPolicy.canSubmit(voiceMediaId: nil, localVoicePath: nil, reasonTag: nil, transcript: "今天去同学家玩了"))
        XCTAssertEqual(IncompleteReasonPolicy.successCopy(serverMessage: nil), "谢谢你告诉爸爸，今天辛苦啦，先休息一下吧")
        XCTAssertFalse(IncompleteReasonPolicy.canMutateToday(reasonDate: BusinessDate(iso: "2026-12-25")!, today: BusinessDate(iso: "2026-12-26")!))
        XCTAssertTrue(
            IncompleteReasonPolicy.canWithdraw(
                contentDeleted: false,
                reasonDate: BusinessDate(iso: "2026-12-26")!,
                today: BusinessDate(iso: "2026-12-26")!
            )
        )
        XCTAssertFalse(
            IncompleteReasonPolicy.canWithdraw(
                contentDeleted: true,
                reasonDate: BusinessDate(iso: "2026-12-26")!,
                today: BusinessDate(iso: "2026-12-26")!
            )
        )
        XCTAssertFalse(
            IncompleteReasonPolicy.canWithdraw(
                contentDeleted: false,
                reasonDate: BusinessDate(iso: "2026-12-25")!,
                today: BusinessDate(iso: "2026-12-26")!
            )
        )
    }

    func testIncompleteReasonCoverageHidesEntryForAllRemainingAndFullPerItem() {
        let unfinishedReading = [
            IncompletePlanItemState(planItemId: "p-rd", name: "阅读", status: "pending", explained: false)
        ]
        XCTAssertTrue(
            IncompleteReasonPolicy.shouldShowHomeEntry(planState: "planned", items: unfinishedReading, reasons: [])
        )

        let allRemaining = HomeIncompleteReasonDTO(
            id: "reason-all",
            targetItemIds: ["p-rd"],
            status: "active",
            version: 1,
            transcript: "今天去同学家玩了",
            targetType: "all_remaining"
        )
        XCTAssertTrue(
            IncompleteReasonPolicy.shouldShowExplainedCard(
                planState: "planned",
                items: unfinishedReading,
                reasons: [allRemaining]
            )
        )
        XCTAssertFalse(
            IncompleteReasonPolicy.shouldShowHomeEntry(
                planState: "planned",
                items: unfinishedReading,
                reasons: [allRemaining]
            )
        )
        XCTAssertEqual(
            IncompleteReasonPolicy.remainingUnexplainedItems(items: unfinishedReading, reasons: [allRemaining]).count,
            0
        )

        let twoUnfinished = [
            IncompletePlanItemState(planItemId: "p-en", name: "英语", status: "pending", explained: false),
            IncompletePlanItemState(planItemId: "p-rd", name: "阅读", status: "pending", explained: false)
        ]
        let fullPerItem = [
            HomeIncompleteReasonDTO(id: "r-en", targetItemIds: ["p-en"], status: "active", version: 1, transcript: "英语没做完", targetType: "single"),
            HomeIncompleteReasonDTO(id: "r-rd", targetItemIds: ["p-rd"], status: "active", version: 1, transcript: "阅读没做完", targetType: "single")
        ]
        XCTAssertFalse(
            IncompleteReasonPolicy.shouldShowHomeEntry(planState: "planned", items: twoUnfinished, reasons: fullPerItem)
        )
        XCTAssertTrue(
            IncompleteReasonPolicy.shouldShowExplainedCard(planState: "planned", items: twoUnfinished, reasons: fullPerItem)
        )
    }

    func testIncompleteReasonPartialCoverageKeepsEntryAndWithdrawRestoresIt() {
        let twoUnfinished = [
            IncompletePlanItemState(planItemId: "p-en", name: "英语", status: "pending", explained: false),
            IncompletePlanItemState(planItemId: "p-rd", name: "阅读", status: "pending", explained: false)
        ]
        let partial = HomeIncompleteReasonDTO(
            id: "r-en",
            targetItemIds: ["p-en"],
            status: "active",
            version: 1,
            transcript: "英语作业多",
            targetType: "single"
        )
        XCTAssertTrue(
            IncompleteReasonPolicy.shouldShowHomeEntry(planState: "planned", items: twoUnfinished, reasons: [partial])
        )
        XCTAssertEqual(
            IncompleteReasonPolicy.remainingUnexplainedItems(items: twoUnfinished, reasons: [partial]).map(\.planItemId),
            ["p-rd"]
        )
        XCTAssertTrue(
            IncompleteReasonPolicy.shouldShowExplainedCard(planState: "planned", items: twoUnfinished, reasons: [partial])
        )

        let withdrawn = HomeIncompleteReasonDTO(
            id: "reason-all",
            targetItemIds: ["p-rd"],
            status: "withdrawn",
            version: 2,
            transcript: "今天去同学家玩了",
            targetType: "all_remaining"
        )
        let onlyReading = [
            IncompletePlanItemState(planItemId: "p-rd", name: "阅读", status: "pending", explained: false)
        ]
        XCTAssertTrue(
            IncompleteReasonPolicy.shouldShowHomeEntry(planState: "planned", items: onlyReading, reasons: [withdrawn])
        )
        XCTAssertFalse(
            IncompleteReasonPolicy.shouldShowExplainedCard(planState: "planned", items: onlyReading, reasons: [withdrawn])
        )
        XCTAssertEqual(
            IncompleteReasonPolicy.remainingUnexplainedItems(items: onlyReading, reasons: [withdrawn]).map(\.planItemId),
            ["p-rd"]
        )
    }

    func testHomeIncompleteReasonDTODecodesTargetType() throws {
        let json = """
        {"id":"r-all","targetType":"all_remaining","targetItemIds":["p-rd"],"status":"active","version":1,"transcript":"今天去同学家玩了"}
        """.data(using: .utf8)!
        let dto = try JSONDecoder().decode(HomeIncompleteReasonDTO.self, from: json)
        XCTAssertEqual(dto.targetType, "all_remaining")
        XCTAssertEqual(dto.targetItemIds, ["p-rd"])
    }

    func testPatchIncompleteReasonEndpointCarriesVersionAndIdempotencyHeaders() throws {
        let body = CreateIncompleteReasonRequest(
            businessDate: BusinessDate(iso: "2026-12-26")!,
            targetType: "all_remaining",
            targetItemIds: ["p-rd"],
            voiceMediaId: nil,
            transcript: "今天下课晚了",
            reasonTag: "late_class",
            planVersion: 1,
            assignmentVersion: nil,
            overwriteConfirmed: true,
            version: 2
        )
        let endpoint = try Endpoints.patchIncompleteReason(id: "reason-1", body: body)
        XCTAssertEqual(endpoint.method, "PATCH")
        XCTAssertEqual(endpoint.path, "/incomplete-reasons/reason-1")
        let encoded = String(data: endpoint.body ?? Data(), encoding: .utf8) ?? ""
        XCTAssertTrue(encoded.contains("\"version\":2") || encoded.contains("\"version\": 2"))
        let request = RequestFactory.make(endpoint: endpoint, deviceToken: "tok", idempotencyKey: "patch-1")
        XCTAssertEqual(request.headers["Idempotency-Key"], "patch-1")
        XCTAssertEqual(request.headers["X-Client-Request-Id"], "patch-1")

        let delete = Endpoints.deleteIncompleteReason(id: "reason-2", version: 1)
        XCTAssertEqual(delete.method, "DELETE")
        XCTAssertEqual(delete.query["version"], "1")
    }

    func testHomeV6GroupingMergeBreakthroughAndDadNoteTextOnly() {
        let today = BusinessDate(iso: "2026-12-26")!
        let records = [
            sampleRecord(id: "e1", type: "english", value: 20, at: "2026-12-26T14:20:00+08:00", breakthrough: false),
            sampleRecord(id: "e2", type: "english", value: 15, at: "2026-12-26T19:30:00+08:00", breakthrough: false),
            sampleRecord(id: "rope-1", type: "rope", value: 128, at: "2026-12-26T18:00:00+08:00", breakthrough: true),
            sampleRecord(id: "local-1", type: "dance", value: 20, at: "2026-12-26T19:00:00+08:00", breakthrough: true)
        ]
        let catalog = [
            sampleType(id: "english", name: "英语", metric: "minutes", unit: "分钟"),
            sampleType(id: "rope", name: "跳绳", metric: "count", unit: "个"),
            sampleType(id: "dance", name: "舞蹈", metric: "minutes", unit: "分钟")
        ]
        let groups = HomeV6Policy.groupedRecords(records, catalog: catalog)
        let english = groups.first { $0.activityTypeId == "english" }!
        XCTAssertEqual(english.count, 2)
        XCTAssertEqual(english.totalValue, 35)
        XCTAssertEqual(HomeV6Policy.scoreCaption(group: english, unit: "分钟", metricType: "minutes"), "共 35 分钟")
        XCTAssertEqual(HomeV6Policy.countCapsule(english.count), "今日 2 次")
        XCTAssertFalse(english.showsBreakthrough)

        let rope = groups.first { $0.activityTypeId == "rope" }!
        XCTAssertTrue(rope.showsBreakthrough)
        XCTAssertEqual(HomeV6Policy.scoreCaption(group: rope, unit: "个", metricType: "count"), "128 个")
        XCTAssertNil(HomeV6Policy.countCapsule(1))

        let dance = groups.first { $0.activityTypeId == "dance" }!
        XCTAssertFalse(dance.showsBreakthrough)
        XCTAssertTrue(dance.hasPendingRecord)

        let extras = HomeV6Policy.extraPracticeGroups(
            records: records,
            planItems: [
                HomePlanItemDTO(planItemId: "p-en", activityTypeId: "english", code: "english_daily", name: "英语", status: "completed", explained: false, completedLater: false)
            ],
            catalog: catalog
        )
        XCTAssertEqual(Set(extras.map(\.activityTypeId)), ["rope", "dance"])

        XCTAssertFalse(HomeV6Policy.showsProgressRing(planState: "planned", plannedCount: 0))
        XCTAssertFalse(HomeV6Policy.showsProgressRing(planState: "rest", plannedCount: 0))
        XCTAssertTrue(HomeV6Policy.showsProgressRing(planState: "planned", plannedCount: 4))
        XCTAssertEqual(HomeV6Policy.dadMessageText(nil), nil)
        let voiceOnly = DadNoteDTO(
            id: "n1",
            targetDate: today,
            contentType: "VOICE",
            content: nil,
            hasAudio: true,
            audioMediaId: "m1",
            durationSec: 5,
            transcriptAvailable: false,
            transcript: nil,
            readAt: nil,
            playedAt: nil,
            version: 1
        )
        XCTAssertNil(HomeV6Policy.dadMessageText(voiceOnly))
        var textNote = voiceOnly
        textNote.content = "不错不错，昨天跳绳和钢琴都很认真，今天也继续加油呀！"
        XCTAssertEqual(HomeV6Policy.dadMessageText(textNote), textNote.content)
        XCTAssertFalse(HomeV6Policy.bannedHomeCopy.contains("今日打卡"))
        XCTAssertEqual(HomeV6Policy.quoteTitle, "每日一诗")
        XCTAssertTrue(HomeV6Policy.showsQuoteAuthor("唐·高骈《对雪》"))
        XCTAssertFalse(HomeV6Policy.showsQuoteAuthor("  "))
        XCTAssertEqual(HomeV6Policy.trimmedQuoteField("六出飞花入户时，坐看青竹变琼枝。"), "六出飞花入户时，坐看青竹变琼枝。")
    }

    func testInlineEditPendingOutlierIdempotencyAndPBRules() throws {
        let synced = sampleRecord(id: "rec-1", type: "english", value: 20, at: "2026-12-26T18:00:00+08:00", breakthrough: false)
        let pending = sampleRecord(id: "local-abc", type: "english", value: 20, at: "2026-12-26T18:00:00+08:00", breakthrough: false)
        XCTAssertTrue(HomeRecordEditPolicy.canEdit(synced))
        XCTAssertFalse(HomeRecordEditPolicy.canEdit(pending))
        XCTAssertEqual(HomeRecordEditPolicy.actionForMainRow(records: [synced]), .openEditor(recordId: "rec-1"))
        XCTAssertEqual(HomeRecordEditPolicy.actionForMainRow(records: [pending]), .blockedPending)
        XCTAssertEqual(
            HomeRecordEditPolicy.actionForMainRow(records: [synced, sampleRecord(id: "rec-2", type: "english", value: 15, at: "2026-12-26T19:00:00+08:00", breakthrough: false)]),
            .toggleSubrows(activityTypeId: "english")
        )
        XCTAssertFalse(HomeRecordEditPolicy.canSave(originalValue: 20, newValue: 20, metricType: "minutes"))
        XCTAssertTrue(HomeRecordEditPolicy.canSave(originalValue: 20, newValue: 25, metricType: "minutes"))
        XCTAssertFalse(HomeRecordEditPolicy.canSave(originalValue: 20, newValue: 0, metricType: "minutes"))
        XCTAssertFalse(HomeRecordEditPolicy.shouldQueueOfflineEdit())
        XCTAssertFalse(HomeRecordEditPolicy.shouldCelebrateAfterEdit())
        XCTAssertFalse(HomeRecordEditPolicy.shouldOpenShareCardAfterEdit())
        XCTAssertTrue(HomeRecordEditPolicy.shouldInvalidateBreakthroughCache())
        XCTAssertEqual(HomeRecordEditPolicy.sheetTitle(activityName: "英语"), "修改今日记录 · 英语")
        XCTAssertTrue(HomeRecordEditPolicy.opensRecordPage)
        XCTAssertEqual(HomeRecordEditPolicy.recordPageSaveTitle, "保存修改")

        let firstKey = HomeRecordEditPolicy.nextIdempotencyKey(previous: nil, outlierConfirmed: false)
        XCTAssertEqual(HomeRecordEditPolicy.nextIdempotencyKey(previous: firstKey, outlierConfirmed: false), firstKey)
        XCTAssertNotEqual(HomeRecordEditPolicy.nextIdempotencyKey(previous: firstKey, outlierConfirmed: true), firstKey)

        let today = BusinessDate(iso: "2026-12-26")!
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = BusinessCalendar.timeZone
        let noon = calendar.date(from: DateComponents(year: 2026, month: 12, day: 26, hour: 12))!
        XCTAssertTrue(HomeRecordEditPolicy.isSameBusinessDay(recordDate: today, today: today, now: noon))
        let afterMidnight = calendar.date(from: DateComponents(year: 2026, month: 12, day: 27, hour: 0, minute: 1))!
        XCTAssertFalse(HomeRecordEditPolicy.isSameBusinessDay(recordDate: today, today: today, now: afterMidnight))

        let patch = try Endpoints.patchActivityRecord(
            id: "rec-1",
            body: PatchActivityRecordRequest(version: 3, value: 25, outlierConfirmToken: "tok-out")
        )
        let request = RequestFactory.make(endpoint: patch, deviceToken: "tok", idempotencyKey: firstKey)
        XCTAssertEqual(request.headers["Idempotency-Key"], firstKey)
        XCTAssertEqual(request.headers["X-Client-Request-Id"], firstKey)
        let body = String(data: patch.body ?? Data(), encoding: .utf8) ?? ""
        XCTAssertTrue(body.contains("\"version\":3") || body.contains("\"version\": 3"))
        XCTAssertTrue(body.contains("\"value\":25") || body.contains("\"value\": 25"))
        XCTAssertTrue(body.contains("tok-out"))
    }

    func testWeekDotsCountCheckedInDaysSeparatelyFromStreak() {
        let today = BusinessDate(iso: "2026-12-26")!
        let days = [
            CheckInMonthDayDTO(businessDate: BusinessDate(iso: "2026-12-22")!, status: "completed"),
            CheckInMonthDayDTO(businessDate: BusinessDate(iso: "2026-12-23")!, status: "completed"),
            CheckInMonthDayDTO(businessDate: BusinessDate(iso: "2026-12-24")!, status: "explained"),
            CheckInMonthDayDTO(businessDate: BusinessDate(iso: "2026-12-25")!, status: "completed"),
            CheckInMonthDayDTO(businessDate: BusinessDate(iso: "2026-12-26")!, status: "completed")
        ]
        let dots = HomeV6Policy.weekDots(today: today, days: days)
        XCTAssertEqual(dots.map(\.weekdayLabel), ["一", "二", "三", "四", "五", "六", "日"])
        XCTAssertEqual(HomeV6Policy.weekDayLabels, ["一", "二", "三", "四", "五", "六", "日"])
        XCTAssertEqual(HomeV6Policy.weekColumnSpacing(innerWidth: 400), 6)
        XCTAssertEqual(HomeV6Policy.weekColumnMinWidth(innerWidth: 400), 28)
        XCTAssertFalse(HomeV6Policy.weekPersistUsesSideBySide(innerWidth: 360))
        XCTAssertTrue(HomeV6Policy.weekPersistUsesSideBySide(innerWidth: 420))
        XCTAssertTrue(HomeV6Policy.weekPersistUsesSideBySide(innerWidth: 492))
        XCTAssertFalse(HomeV6Policy.showsBottomGenerateTodayCard)
        XCTAssertEqual(HomeV6Policy.generateTodayCardButtonCount(hasValidRecord: true, allCompletePromptVisible: true), 1)
        XCTAssertEqual(HomeV6Policy.generateTodayCardButtonCount(hasValidRecord: true, allCompletePromptVisible: false), 1)
        XCTAssertFalse(RecordPresentationPolicy.showsTodayRecordsOnPicker)
        XCTAssertEqual(HomeV6Policy.weekCheckedInCount(dots), 5)
        XCTAssertTrue(dots[5].isToday)
        XCTAssertTrue(dots[5].checkedIn)
        XCTAssertTrue(dots[6].isFuture)
        XCTAssertEqual(HomeV6Policy.weekEncouragement(checkedInDays: 5), "已经打卡 5 天，真棒！")
    }

    private func sampleRecord(id: String, type: String, value: Int, at: String, breakthrough: Bool) -> ActivityRecordDTO {
        ActivityRecordDTO(
            id: id,
            activityTypeId: type,
            name: type,
            value: value,
            unit: type == "rope" ? "个" : "分钟",
            completedAt: at,
            businessDate: BusinessDate(iso: "2026-12-26")!,
            source: "plan",
            isBreakthrough: breakthrough,
            version: 1
        )
    }

    private func sampleType(id: String, name: String, metric: String, unit: String) -> ActivityTypeDTO {
        ActivityTypeDTO(
            id: id,
            code: id,
            name: name,
            category: "interest",
            iconKey: id,
            metricType: metric,
            unit: unit,
            pbEnabled: true,
            softLimit: 120,
            hardLimit: 1440,
            isPreset: true,
            isActive: true,
            version: 1
        )
    }
}
