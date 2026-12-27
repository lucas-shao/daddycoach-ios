import Algorithms
import Domain
import Wire
import XCTest

final class WeeklyPlanFlatV1Tests: XCTestCase {
    func testHomePrefersFlatItemsAndIgnoresMandatoryMirror() throws {
        let json = """
        {
          "state":"planned",
          "items":[
            {"planItemId":"p-en","activityTypeId":"english-daily","code":"english_daily","name":"英语","status":"pending","explained":false,"completedLater":false},
            {"planItemId":"p-rd","activityTypeId":"reading","code":"reading","name":"阅读","status":"candidate","explained":false,"completedLater":false}
          ],
          "mandatory":[
            {"planItemId":"p-en","activityTypeId":"english-daily","code":"english_daily","name":"英语","status":"pending","explained":false,"completedLater":false},
            {"planItemId":"p-rd","activityTypeId":"reading","code":"reading","name":"阅读","status":"pending","explained":false,"completedLater":false}
          ],
          "optional":[
            {"planItemId":"p-rd","activityTypeId":"reading","code":"reading","name":"阅读","status":"pending","explained":false,"completedLater":false}
          ]
        }
        """.data(using: .utf8)!
        let plan = try JSONDecoder().decode(HomePlanDTO.self, from: json)
        XCTAssertFalse(plan.isLegacyPayload)
        XCTAssertEqual(plan.resolvedItems.map(\.planItemId), ["p-en", "p-rd"])
        XCTAssertEqual(plan.resolvedItems.map(\.status), ["pending", "pending"])
        XCTAssertEqual(plan.resolvedItems.count, 2)
    }

    func testLegacyHomeCacheFallsBackToMandatoryPlusOptionalAndDedupes() throws {
        let json = """
        {
          "state":"planned",
          "mandatory":[
            {"planItemId":"p1","activityTypeId":"piano","code":"piano","name":"钢琴","status":"completed","explained":false,"completedLater":false}
          ],
          "optional":[
            {"planItemId":"p1","activityTypeId":"piano","code":"piano","name":"钢琴","status":"completed","explained":false,"completedLater":false},
            {"planItemId":"p2","activityTypeId":"rope","code":"rope","name":"跳绳","status":"candidate","explained":false,"completedLater":false},
            {"planItemId":"p3","activityTypeId":"math","code":"math","name":"数学","status":"pending","explained":false,"completedLater":false}
          ]
        }
        """.data(using: .utf8)!
        let plan = try JSONDecoder().decode(HomePlanDTO.self, from: json)
        XCTAssertTrue(plan.isLegacyPayload)
        XCTAssertEqual(plan.resolvedItems.map(\.planItemId), ["p1", "p2", "p3"])
        XCTAssertEqual(plan.resolvedItems[1].status, "pending")
        let visible = ActivityVisibilityPolicy.visibleHomeItems(plan.resolvedItems)
        XCTAssertEqual(visible.map(\.name), ["钢琴", "跳绳"])
        XCTAssertEqual(PlanItemListPolicy.progressCaption(completed: 1, planned: 2), "已完成 1/2 项")
    }

    func testCheckInDetailPrefersItemsAndFallsBackToLegacyPools() throws {
        let modern = """
        {
          "businessDate":"2026-12-25",
          "checkIn":{"status":"completed","plannedCount":1,"completedCount":1},
          "items":[{"planItemId":"rope-1","name":"跳绳","status":"completed"}],
          "mandatory":[{"planItemId":"rope-1","name":"跳绳","status":"completed"}],
          "optional":[],
          "activities":[]
        }
        """.data(using: .utf8)!
        let detail = try JSONDecoder().decode(CheckInDetailDTO.self, from: modern)
        XCTAssertEqual(detail.resolvedItems.map(\.name), ["跳绳"])

        let legacy = """
        {
          "businessDate":"2027-01-01",
          "checkIn":{"status":"pending","plannedCount":1,"completedCount":0},
          "mandatory":[],
          "optional":[{"planItemId":"rope-2","name":"跳绳","status":"candidate"}],
          "activities":[]
        }
        """.data(using: .utf8)!
        let old = try JSONDecoder().decode(CheckInDetailDTO.self, from: legacy)
        XCTAssertEqual(old.resolvedItems.map(\.name), ["跳绳"])
        XCTAssertEqual(old.resolvedItems.first?.status, "pending")
    }

    func testWeeklyPlanDTODefaultsMissingLegacyCountsAndTypes() throws {
        let json = """
        {
          "weekStart":"2026-12-28",
          "days":[
            {"businessDate":"2026-12-28","items":[{"activityTypeId":"rope","name":"跳绳"}]}
          ]
        }
        """.data(using: .utf8)!
        let plan = try JSONDecoder().decode(WeeklyPlanDTO.self, from: json)
        XCTAssertEqual(plan.version, 0)
        XCTAssertEqual(plan.days.first?.mandatoryCount, 1)
        XCTAssertEqual(plan.days.first?.poolCount, 0)
        XCTAssertEqual(plan.days.first?.expectedDrawCount, 0)
        XCTAssertEqual(plan.days.first?.items.first?.requirementType, "MANDATORY")
        XCTAssertEqual(plan.days.first?.items.first?.status, "pending")
    }

    func testBlankWeekPrefillCopyLastWeekAndMandatorySavePayload() throws {
        let catalog = [
            sampleType(id: "01ENGDDAYY0000000000000001", code: "english_daily", name: "英语"),
            sampleType(id: "01READNG000000000000000001", code: "reading", name: "阅读"),
            sampleType(id: "01ROPE00000000000000000001", code: "rope", name: "跳绳")
        ]
        let blankDays = try weekDays(itemJSON: "[]")
        let prefilled = WeeklyPlanDraftPolicy.applyingBlankWeekPrefill(
            days: blankDays,
            draft: [:],
            catalog: catalog,
            alreadyApplied: false
        )
        XCTAssertEqual(prefilled.draft.count, 7)
        XCTAssertEqual(prefilled.draft[blankDays[0].businessDate]?.map(\.name), ["英语", "阅读"])

        let previewJSON = """
        {"sourceWeekStart":"2026-12-21","skippedInactiveCount":1,"days":[
          {"businessDate":"\(blankDays[0].businessDate.iso)","items":[
            {"activityTypeId":"01ROPE00000000000000000001","requirementType":"OPTIONAL_POOL"},
            {"activityTypeId":"missing-type","requirementType":"MANDATORY"},
            {"activityTypeId":"01ROPE00000000000000000001","requirementType":"OPTIONAL_POOL"}
          ]}
        ]}
        """.data(using: .utf8)!
        let preview = try JSONDecoder().decode(CopyPreviewDTO.self, from: previewJSON)
        var current = prefilled.draft
        current[blankDays[0].businessDate] = [
            WeeklyPlanDraftItem(activityTypeId: "01ENGDDAYY0000000000000001", name: "英语", locked: true, status: "completed")
        ]
        let copied = WeeklyPlanDraftPolicy.applyingCopyPreview(
            preview: preview,
            days: blankDays,
            currentDraft: current,
            catalog: catalog
        )
        XCTAssertTrue(copied.skippedInactive)
        XCTAssertEqual(copied.draft[blankDays[0].businessDate]?.map(\.name), ["英语", "跳绳"])
        XCTAssertEqual(copied.draft[blankDays[0].businessDate]?.first?.locked, true)

        let afterCopy = WeeklyPlanDraftPolicy.applyingBlankWeekPrefill(
            days: blankDays,
            draft: copied.draft,
            catalog: catalog,
            alreadyApplied: true
        )
        XCTAssertEqual(afterCopy.draft[blankDays[1].businessDate]?.map(\.name), ["英语", "阅读"])

        let payload = WeeklyPlanDraftPolicy.saveDays(
            dates: blankDays.map(\.businessDate),
            draft: [
                blankDays[0].businessDate: [
                    WeeklyPlanDraftItem(activityTypeId: "01ROPE00000000000000000001", name: "跳绳", requirementType: "OPTIONAL_POOL"),
                    WeeklyPlanDraftItem(activityTypeId: "01ENGDDAYY0000000000000001", name: "英语")
                ]
            ]
        )
        XCTAssertEqual(payload[0].items.map(\.requirementType), ["MANDATORY", "MANDATORY"])
        XCTAssertEqual(payload[0].items.map(\.activityTypeId), ["01ROPE00000000000000000001", "01ENGDDAYY0000000000000001"])
        XCTAssertEqual(WeeklyPlanDraftItem(activityTypeId: "a", name: "英语").id, "a")
        XCTAssertFalse(WeeklyPlanDraftPolicy.canRemove(
            WeeklyPlanDraftItem(activityTypeId: "a", name: "英语", locked: true),
            dayEditable: true
        ))
    }

    func testShareCardOrdersCompletedPlanItemsThenExtrasWithoutPoolCopy() {
        let today = BusinessDate(iso: "2026-12-26")!
        var context = ShareCardBuildContext(
            today: today,
            catalog: [
                ShareCardCatalogType(id: "piano", code: "piano", name: "钢琴", category: "interest", iconKey: "piano", metricType: "minutes", unit: "分钟", pbEnabled: true, isPreset: true, isActive: true),
                ShareCardCatalogType(id: "dance", code: "dance", name: "舞蹈", category: "interest", iconKey: "dance", metricType: "completion", unit: nil, pbEnabled: false, isPreset: true, isActive: true),
                ShareCardCatalogType(id: "rope", code: "rope", name: "跳绳", category: "sport", iconKey: "rope", metricType: "count", unit: "个", pbEnabled: true, isPreset: true, isActive: true)
            ],
            records: [
                ShareCardRecordSnapshot(id: "r-piano", activityTypeId: "piano", value: 25, unit: "分钟", completedAt: "2026-12-26T18:28:00+08:00", businessDate: today, source: "plan", isBreakthrough: false, version: 1),
                ShareCardRecordSnapshot(id: "r-dance", activityTypeId: "dance", value: nil, unit: nil, completedAt: "2026-12-26T18:40:00+08:00", businessDate: today, source: "optional", isBreakthrough: false, version: 1),
                ShareCardRecordSnapshot(id: "r-rope", activityTypeId: "rope", value: 80, unit: "个", completedAt: "2026-12-26T19:00:00+08:00", businessDate: today, source: "extra", isBreakthrough: false, version: 1)
            ],
            checkIn: ShareCardCheckInSnapshot(status: "completed", plannedCount: 2, completedCount: 2, streakDays: 1, serverConfirmed: true),
            planItems: [
                ShareCardPlanItemSnapshot(activityTypeId: "piano", code: "piano", name: "钢琴", status: "completed", source: .mandatory),
                ShareCardPlanItemSnapshot(activityTypeId: "dance", code: "dance", name: "舞蹈", status: "completed", source: .optional)
            ]
        )
        guard case .ready(let model) = ShareCardPolicy.buildDaily(date: today, context: context) else {
            return XCTFail("expected daily card")
        }
        XCTAssertEqual(model.items.map(\.name), ["钢琴", "舞蹈", "跳绳"])
        let blob = ([model.title, model.progressCaption ?? "", model.accessibilitySummary] + model.items.map(\.name)).joined()
        for banned in ["必打卡", "选择池", "今日选择", "换一换", "选做", "从你的选择池抽到"] {
            XCTAssertFalse(blob.contains(banned), banned)
        }
        context.planItems[1].status = "pending"
        guard case .ready(let partial) = ShareCardPolicy.buildDaily(date: today, context: context) else {
            return XCTFail("expected daily card")
        }
        XCTAssertEqual(partial.items.map(\.name), ["钢琴", "舞蹈", "跳绳"])
    }

    func testSaveStayAndRecordPopGuard() {
        let record = AppRoute.recordActivity(activityTypeId: "english", planItemId: "p-en", source: .plan)
        XCTAssertTrue(RecordNavigationPolicy.isRecordRoute(.recordActivityEdit(recordId: "r-en")))
        let origin = RecordNavigationPolicy.Origin(path: [record], navigationId: "nav-1")
        XCTAssertTrue(
            RecordNavigationPolicy.shouldPopAfterRecord(
                currentPath: [record],
                currentNavigationId: "nav-1",
                origin: origin
            )
        )
        XCTAssertFalse(
            RecordNavigationPolicy.shouldPopAfterRecord(
                currentPath: [.weeklyPlan],
                currentNavigationId: "nav-1",
                origin: origin
            )
        )
        XCTAssertFalse(
            RecordNavigationPolicy.shouldPopAfterRecord(
                currentPath: [record],
                currentNavigationId: "nav-2",
                origin: origin
            )
        )
        XCTAssertEqual(
            RecordNavigationPolicy.pathAfterSuccessfulSave(currentPath: [.weeklyPlan]),
            [.weeklyPlan]
        )
        XCTAssertTrue(RecordNavigationPolicy.weekSelectionAfterSave(showingNextWeek: false) == false)
        XCTAssertEqual(RecordNavigationPolicy.selectedDayAfterSave(selectedDayISO: "2026-12-30"), "2026-12-30")
        XCTAssertEqual(ProductCopy.weeklyPlanSaved, "周计划已保存")
        XCTAssertEqual(RecordNavigationPolicy.weeklyPlanSavedToast, "周计划已保存")
    }

    private func weekDays(itemJSON: String) throws -> [WeeklyPlanDayDTO] {
        let dates = ["2026-12-28", "2026-12-29", "2026-12-30", "2026-12-31", "2027-01-01", "2027-01-02", "2027-01-03"]
        return try dates.map { iso in
            let json = """
            {"businessDate":"\(iso)","editable":true,"isRestDay":true,"items":\(itemJSON)}
            """.data(using: .utf8)!
            return try JSONDecoder().decode(WeeklyPlanDayDTO.self, from: json)
        }
    }

    private func sampleType(id: String, code: String, name: String) -> ActivityTypeDTO {
        ActivityTypeDTO(
            id: id,
            code: code,
            name: name,
            category: "interest",
            iconKey: code,
            metricType: "minutes",
            unit: "分钟",
            pbEnabled: true,
            softLimit: 120,
            hardLimit: 1440,
            isPreset: true,
            isActive: true,
            version: 1
        )
    }
}
