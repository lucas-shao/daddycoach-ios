import Algorithms
import Domain
import Wire
import XCTest

final class EnglishReadingCheckinTests: XCTestCase {
    func testOrdinaryEnglishAndReadingStayVisibleWhileLearningItemsStayHidden() throws {
        XCTAssertFalse(FeatureFlags.learningEnabled)
        XCTAssertEqual(ActivityVisibilityPolicy.learningCodes, ["math", "english"])
        XCTAssertFalse(ActivityVisibilityPolicy.isLearningPlanItem(code: "english_daily", name: "英语"))
        XCTAssertFalse(ActivityVisibilityPolicy.isLearningPlanItem(code: "reading", name: "阅读"))
        XCTAssertFalse(ActivityVisibilityPolicy.isLearningPlanItem(code: "", name: "英语"))
        XCTAssertTrue(ActivityVisibilityPolicy.isLearningPlanItem(code: "english", name: "英文"))
        XCTAssertTrue(ActivityVisibilityPolicy.isLearningPlanItem(code: "math", name: "数学"))
        XCTAssertTrue(ActivityVisibilityPolicy.isLearningPlanItem(code: "", name: "英文"))
        XCTAssertTrue(ActivityVisibilityPolicy.isLearningPlanItem(code: "", name: "数学"))

        let types = [
            sampleType(id: "piano", code: "piano", name: "钢琴", category: "interest", metric: "minutes"),
            sampleType(id: "english-daily", code: "english_daily", name: "英语", category: "interest", metric: "minutes"),
            sampleType(id: "reading", code: "reading", name: "阅读", category: "interest", metric: "minutes"),
            sampleType(id: "math", code: "math", name: "数学", category: "learning", metric: "learning"),
            sampleType(id: "english", code: "english", name: "英文", category: "learning", metric: "learning")
        ]
        XCTAssertEqual(
            ActivityVisibilityPolicy.visibleTypes(types).map(\.code),
            ["piano", "english_daily", "reading"]
        )
        XCTAssertEqual(
            ActivityVisibilityPolicy.selectablePlanTypes(types).map(\.code),
            ["piano", "english_daily", "reading"]
        )
        XCTAssertEqual(
            Set(ActivityTypePolicy.recordableTypes(types).map(\.code)),
            ["piano", "english_daily", "reading"]
        )
        XCTAssertEqual(
            ActivityTypePolicy.catalogForManagement(types).filter(\.isPreset).map(\.code).sorted(),
            ["english_daily", "piano", "reading"]
        )

        let homeItems = [
            HomePlanItemDTO(planItemId: "p1", activityTypeId: "english-daily", code: "english_daily", name: "英语", status: "pending", explained: false, completedLater: false),
            HomePlanItemDTO(planItemId: "p2", activityTypeId: "reading", code: "reading", name: "阅读", status: "pending", explained: false, completedLater: false),
            HomePlanItemDTO(planItemId: "p3", activityTypeId: "english", code: "english", name: "英文", status: "pending", explained: false, completedLater: false),
            HomePlanItemDTO(planItemId: "p4", activityTypeId: "math", code: "math", name: "数学", status: "pending", explained: false, completedLater: false)
        ]
        XCTAssertEqual(ActivityVisibilityPolicy.visibleHomeItems(homeItems).map(\.code), ["english_daily", "reading"])

        let weekly = try JSONDecoder().decode([WeeklyPlanItemDTO].self, from: Data("""
        [
          {"id":"w1","activityTypeId":"english-daily","code":"english_daily","name":"英语","requirementType":"MANDATORY","displayOrder":1,"status":"pending","locked":false},
          {"id":"w2","activityTypeId":"english","code":"english","name":"英文","requirementType":"MANDATORY","displayOrder":2,"status":"pending","locked":false}
        ]
        """.utf8))
        XCTAssertEqual(ActivityVisibilityPolicy.visibleWeeklyItems(weekly).map(\.code), ["english_daily"])

        let checkInItems = [
            CheckInDetailItemDTO(planItemId: "c1", name: "英语", status: "pending", completedAt: nil, result: nil, isBreakthrough: false, explained: false, completedLater: false, assignmentNote: nil),
            CheckInDetailItemDTO(planItemId: "c2", name: "阅读", status: "pending", completedAt: nil, result: nil, isBreakthrough: false, explained: false, completedLater: false, assignmentNote: nil),
            CheckInDetailItemDTO(planItemId: "c3", name: "英文", status: "pending", completedAt: nil, result: nil, isBreakthrough: false, explained: false, completedLater: false, assignmentNote: nil)
        ]
        XCTAssertEqual(
            ActivityVisibilityPolicy.visibleCheckInItems(checkInItems, catalog: types).map(\.name),
            ["英语", "阅读"]
        )

        let records = [
            sampleRecord(id: "r1", type: "english-daily", name: "英语", value: 20),
            sampleRecord(id: "r2", type: "reading", name: "阅读", value: 30),
            sampleRecord(id: "r3", type: "english", name: "英文", value: 5),
            sampleRecord(id: "r4", type: "math", name: "数学", value: 1)
        ]
        XCTAssertEqual(
            ActivityVisibilityPolicy.visibleRecords(records, catalog: types).map(\.id),
            ["r1", "r2"]
        )

        XCTAssertEqual(LearningRouteGuard.resolved(.englishEntry), .home)
        XCTAssertEqual(LearningRouteGuard.resolved(.mathEntry), .home)
        XCTAssertTrue(LearningRouteGuard.isLearningRequestPath("/english/phrases"))
        XCTAssertTrue(LearningRouteGuard.isLearningRequestPath("/math/sessions"))
        XCTAssertFalse(LearningRouteGuard.isLearningRequestPath("/activity-records"))
        XCTAssertEqual(HomeEntry.englishStart.resolvedDestination, .home)
        XCTAssertEqual(HomeEntry.englishBottom.resolvedDestination, .home)
        XCTAssertFalse(SpeechProbePolicy.shouldProbeEnglish())
    }

    func testSixPresetActivityCodesAndFallbackCatalogFields() {
        XCTAssertEqual(ActivityCode.englishDaily.rawValue, "english_daily")
        XCTAssertEqual(ActivityCode.reading.rawValue, "reading")
        XCTAssertTrue(ActivityTypeIdentity.isPresetCode("english_daily"))
        XCTAssertTrue(ActivityTypeIdentity.isPresetCode("reading"))
        XCTAssertFalse(ActivityTypeIdentity.isServerAssignedId("english_daily"))
        XCTAssertFalse(ActivityTypeIdentity.isServerAssignedId("reading"))

        let fallback = ActivityTypeIdentity.displayOnlyPresets()
        XCTAssertEqual(fallback.map(\.code), ["piano", "dance", "rope", "juggling", "english_daily", "reading"])

        let english = fallback.first { $0.code == "english_daily" }!
        XCTAssertEqual(english.name, "英语")
        XCTAssertEqual(english.category, "interest")
        XCTAssertEqual(english.iconKey, "english_daily")
        XCTAssertEqual(english.metricType, "minutes")
        XCTAssertEqual(english.unit, "分钟")
        XCTAssertTrue(english.pbEnabled)
        XCTAssertEqual(english.softLimit, 120)
        XCTAssertEqual(english.hardLimit, 1440)
        XCTAssertTrue(english.isPreset)
        XCTAssertTrue(english.isActive)
        XCTAssertTrue(english.id.isEmpty)

        let reading = fallback.first { $0.code == "reading" }!
        XCTAssertEqual(reading.name, "阅读")
        XCTAssertEqual(reading.category, "interest")
        XCTAssertEqual(reading.iconKey, "reading")
        XCTAssertEqual(reading.metricType, "minutes")
        XCTAssertEqual(reading.unit, "分钟")
        XCTAssertTrue(reading.pbEnabled)
        XCTAssertEqual(reading.softLimit, 120)
        XCTAssertEqual(reading.hardLimit, 1440)
        XCTAssertTrue(reading.isPreset)
        XCTAssertTrue(reading.isActive)

        let cached = [
            sampleType(id: "01MAPT0GG2457TXX9QGJP6JS26", code: "piano", name: "钢琴", category: "interest", metric: "minutes"),
            sampleType(id: "01MAPT0GG2457TXX9QGJP6JS30", code: "custom", name: "英语", category: "custom", metric: "minutes", preset: false)
        ]
        let merged = ActivityTypeIdentity.fallbackPresets(cachedCatalog: cached)
        XCTAssertTrue(merged.contains(where: { $0.code == "piano" && $0.id == "01MAPT0GG2457TXX9QGJP6JS26" }))
        XCTAssertFalse(merged.contains(where: { $0.code == "english_daily" }))
        XCTAssertTrue(merged.contains(where: { $0.code == "reading" && $0.id.isEmpty }))
        XCTAssertNil(ActivityTypeIdentity.resolvedServerId(raw: "reading", catalog: merged))
    }

    func testBlankWeekPrefillAndCopyLastWeekStaySeparate() throws {
        let catalog = [
            sampleType(id: "01ENGDDAYY0000000000000001", code: "english_daily", name: "英语", category: "interest", metric: "minutes"),
            sampleType(id: "01READNG000000000000000001", code: "reading", name: "阅读", category: "interest", metric: "minutes")
        ]
        let blankDays = try weekDays(itemJSON: "[]")
        XCTAssertTrue(WeeklyPlanDraftPolicy.isBlankWeek(blankDays))

        let first = WeeklyPlanDraftPolicy.applyingBlankWeekPrefill(
            days: blankDays,
            draft: [:],
            catalog: catalog,
            alreadyApplied: false
        )
        XCTAssertTrue(first.applied)
        XCTAssertEqual(first.draft.count, 7)
        for day in blankDays {
            XCTAssertEqual(first.draft[day.businessDate]?.map(\.name), ["英语", "阅读"])
            XCTAssertEqual(first.draft[day.businessDate]?.map(\.requirementType), ["MANDATORY", "MANDATORY"])
            XCTAssertEqual(
                first.draft[day.businessDate]?.map(\.activityTypeId),
                ["01ENGDDAYY0000000000000001", "01READNG000000000000000001"]
            )
        }

        let cleared = WeeklyPlanDraftPolicy.applyingBlankWeekPrefill(
            days: blankDays,
            draft: [:],
            catalog: catalog,
            alreadyApplied: true
        )
        XCTAssertTrue(cleared.applied)
        XCTAssertTrue(cleared.draft.isEmpty)

        let occupied = try weekDays(
            itemJSON: """
            [{"id":"i1","activityTypeId":"01MAPT0GG2457TXX9QGJP6JS26","code":"piano","name":"钢琴","requirementType":"MANDATORY","displayOrder":1,"status":"pending","locked":false}]
            """
        )
        XCTAssertFalse(WeeklyPlanDraftPolicy.isBlankWeek(occupied))
        let existingDraft = [
            occupied[0].businessDate: [
                WeeklyPlanDraftItem(activityTypeId: "01MAPT0GG2457TXX9QGJP6JS26", name: "钢琴", requirementType: "MANDATORY")
            ]
        ]
        let untouched = WeeklyPlanDraftPolicy.applyingBlankWeekPrefill(
            days: occupied,
            draft: existingDraft,
            catalog: catalog,
            alreadyApplied: false
        )
        XCTAssertEqual(untouched.draft[occupied[0].businessDate]?.map(\.name), ["钢琴"])
        XCTAssertNil(untouched.draft[occupied[1].businessDate])

        let copiedLastWeek = [
            blankDays[0].businessDate: [
                WeeklyPlanDraftItem(activityTypeId: "01MAPT0GG2457TXX9QGJP6JS28", name: "跳绳", requirementType: "OPTIONAL_POOL")
            ]
        ]
        let copied = WeeklyPlanDraftPolicy.applyingBlankWeekPrefill(
            days: blankDays,
            draft: copiedLastWeek,
            catalog: catalog,
            alreadyApplied: true
        )
        XCTAssertEqual(copied.draft[blankDays[0].businessDate]?.map(\.name), ["跳绳"])
        XCTAssertNil(copied.draft[blankDays[1].businessDate])

        let displayOnly = ActivityTypeIdentity.displayOnlyPresets()
        XCTAssertTrue(WeeklyPlanDraftPolicy.defaultMustItems(catalog: displayOnly).isEmpty)
        let skipped = WeeklyPlanDraftPolicy.applyingBlankWeekPrefill(
            days: blankDays,
            draft: [:],
            catalog: displayOnly,
            alreadyApplied: false
        )
        XCTAssertFalse(skipped.applied)
        XCTAssertTrue(skipped.draft.isEmpty)
    }

    private func weekDays(itemJSON: String) throws -> [WeeklyPlanDayDTO] {
        let dates = ["2026-12-21", "2026-12-22", "2026-12-23", "2026-12-24", "2026-12-25", "2026-12-26", "2026-12-27"]
        return try dates.map { iso in
            let json = """
            {"businessDate":"\(iso)","editable":true,"isRestDay":true,"items":\(itemJSON),"mandatoryCount":0,"poolCount":0,"expectedDrawCount":0}
            """.data(using: .utf8)!
            return try JSONDecoder().decode(WeeklyPlanDayDTO.self, from: json)
        }
    }

    private func sampleType(
        id: String,
        code: String,
        name: String,
        category: String,
        metric: String,
        preset: Bool = true
    ) -> ActivityTypeDTO {
        ActivityTypeDTO(
            id: id,
            code: code,
            name: name,
            category: category,
            iconKey: code == "custom" ? "star" : code,
            metricType: metric,
            unit: metric == "minutes" ? "分钟" : "个",
            pbEnabled: metric != "learning",
            softLimit: metric == "minutes" ? 120 : nil,
            hardLimit: metric == "minutes" ? 1440 : nil,
            isPreset: preset,
            isActive: true,
            version: 1
        )
    }

    private func sampleRecord(id: String, type: String, name: String, value: Int) -> ActivityRecordDTO {
        ActivityRecordDTO(
            id: id,
            activityTypeId: type,
            name: name,
            value: value,
            unit: "分钟",
            completedAt: "2026-12-26T18:00:00+08:00",
            businessDate: BusinessDate(iso: "2026-12-26")!,
            source: "plan",
            isBreakthrough: false,
            version: 1
        )
    }
}
