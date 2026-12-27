import Algorithms
import Domain
import Wire
import XCTest

final class DadNoteAndGrowthV1Tests: XCTestCase {
    func testHomeDecodesLatestDadTextNotePresentNullAndAbsent() throws {
        let present = try decodeHome("""
        {
          "businessDate":"2026-12-26",
          "greeting":{"date":"2026-12-26","greetingText":"放学啦","quoteText":"慢慢来","quoteAuthor":"爸爸","funnyTwist":"先喝口水","source":"FALLBACK_BANK"},
          "dadNote":{"id":"n-today","targetDate":"2026-12-26","contentType":"TEXT","content":"今天也加油","hasAudio":false,"version":1,"savedAt":"2026-12-26T21:00:00+08:00"},
          "latestDadTextNote":{"id":"n-latest","targetDate":"2026-12-25","contentType":"TEXT","content":"那天跳绳从 86 个练到 120 个，真坚持！","hasAudio":false,"version":2,"savedAt":"2026-12-26T22:40:00+08:00"},
          "plan":{"state":"planned","mandatory":[],"optional":[]},
          "checkIn":{"status":"partial","plannedCount":2,"completedCount":1},
          "incompleteReasons":[]
        }
        """)
        XCTAssertEqual(present.dadNote?.content, "今天也加油")
        XCTAssertEqual(present.dadNote?.savedAt, "2026-12-26T21:00:00+08:00")
        XCTAssertEqual(present.latestDadTextNote?.targetDate.iso, "2026-12-25")
        XCTAssertEqual(present.latestDadTextNote?.savedAt, "2026-12-26T22:40:00+08:00")
        XCTAssertEqual(HomeV6Policy.latestDadTextNote(present)?.content, "那天跳绳从 86 个练到 120 个，真坚持！")

        let explicitNull = try decodeHome("""
        {
          "businessDate":"2026-12-26",
          "greeting":{"date":"2026-12-26","greetingText":"放学啦","quoteText":"慢慢来","quoteAuthor":"爸爸","funnyTwist":"先喝口水","source":"FALLBACK_BANK"},
          "dadNote":null,
          "latestDadTextNote":null,
          "plan":{"state":"planned","mandatory":[],"optional":[]},
          "checkIn":{"status":"pending","plannedCount":2,"completedCount":0},
          "incompleteReasons":[]
        }
        """)
        XCTAssertNil(explicitNull.latestDadTextNote)
        XCTAssertNil(HomeV6Policy.latestDadTextNote(explicitNull))

        let absent = try decodeHome("""
        {
          "businessDate":"2026-12-26",
          "greeting":{"date":"2026-12-26","greetingText":"放学啦","quoteText":"慢慢来","quoteAuthor":"爸爸","funnyTwist":"先喝口水","source":"FALLBACK_BANK"},
          "dadNote":{"id":"n1","targetDate":"2026-12-26","contentType":"TEXT_VOICE","content":"今天慢慢来","hasAudio":true,"audioMediaId":"m1","durationSec":5,"transcriptAvailable":false,"transcript":null,"readAt":null,"playedAt":null,"version":1},
          "plan":{"state":"planned","mandatory":[],"optional":[]},
          "checkIn":{"status":"pending","plannedCount":2,"completedCount":0},
          "incompleteReasons":[]
        }
        """)
        XCTAssertNil(absent.latestDadTextNote)
        XCTAssertEqual(absent.dadNote?.content, "今天慢慢来")
        XCTAssertNil(absent.dadNote?.savedAt)
        XCTAssertNil(HomeV6Policy.latestDadTextNote(absent))
    }

    func testSavedAtAndTargetDateFormattingUsesShanghaiClock() {
        XCTAssertEqual(DadNoteTextPolicy.savedAtCaption("2026-12-26T22:40:00+08:00"), "12月26日 22:40")
        XCTAssertEqual(DadNoteTextPolicy.savedAtCaption("2026-12-26T14:40:00Z"), "12月26日 22:40")
        XCTAssertNil(DadNoteTextPolicy.savedAtCaption(nil))
        XCTAssertNil(DadNoteTextPolicy.savedAtCaption("  "))
        XCTAssertEqual(DadNoteTextPolicy.homeDatePill(BusinessDate(iso: "2026-12-25")!), "12 月 25 日")
    }

    func testDadNoteTextVisibilityRules() {
        let today = BusinessDate(iso: "2026-12-26")!
        let text = note(content: "  继续加油  ", hasAudio: false, date: "2026-12-25")
        XCTAssertTrue(DadNoteTextPolicy.isVisibleTextNote(text))
        XCTAssertTrue(DadNoteTextPolicy.showsOnHome(text, today: today))
        XCTAssertTrue(GrowthDailyDetailPolicy.showsDadNote(text))
        XCTAssertEqual(DadNoteTextPolicy.trimmedContent(text), "继续加油")

        let blank = note(content: "   ", hasAudio: true, date: "2026-12-25")
        XCTAssertFalse(DadNoteTextPolicy.isVisibleTextNote(blank))
        XCTAssertFalse(GrowthDailyDetailPolicy.showsDadNote(blank))

        let voiceOnly = note(content: nil, hasAudio: true, date: "2026-12-25")
        XCTAssertFalse(DadNoteTextPolicy.isVisibleTextNote(voiceOnly))
        XCTAssertNil(HomeV6Policy.dadMessageText(voiceOnly))
        XCTAssertFalse(GrowthDailyDetailPolicy.showsDadNote(voiceOnly))

        var revoked = text
        revoked.revokedAt = "2026-12-26T08:00:00+08:00"
        XCTAssertFalse(DadNoteTextPolicy.isVisibleTextNote(revoked))
        XCTAssertFalse(DadNoteTextPolicy.showsOnHome(revoked, today: today))

        XCTAssertFalse(DadNoteTextPolicy.isVisibleTextNote(nil))
        XCTAssertFalse(DadNoteTextPolicy.showsOnHome(nil, today: today))

        let tomorrow = note(content: "明天的话", hasAudio: false, date: "2026-12-27")
        XCTAssertTrue(DadNoteTextPolicy.isVisibleTextNote(tomorrow))
        XCTAssertFalse(DadNoteTextPolicy.showsOnHome(tomorrow, today: today))
    }

    func testGrowthDetailStateRulesAndExtraMerge() {
        let today = BusinessDate(iso: "2026-12-26")!
        XCTAssertEqual(
            GrowthDailyDetailPolicy.statusCapsule(date: today, today: today, status: "partial", completed: 1, planned: 2),
            "部分完成 · 1/2"
        )
        XCTAssertEqual(
            GrowthDailyDetailPolicy.statusCapsule(date: today, today: today, status: "completed", completed: 2, planned: 2),
            "全部完成"
        )
        XCTAssertNil(
            GrowthDailyDetailPolicy.statusCapsule(
                date: BusinessDate(iso: "2026-12-27")!,
                today: today,
                status: "unplanned",
                completed: 0,
                planned: 0
            )
        )
        XCTAssertEqual(GrowthDailyDetailPolicy.dayKind(date: BusinessDate(iso: "2026-12-27")!, today: today, status: "unplanned"), .future)
        XCTAssertEqual(GrowthDailyDetailPolicy.dayKind(date: today, today: today, status: "rest"), .rest)
        XCTAssertEqual(GrowthDailyDetailPolicy.headerTitle(date: today, today: today), "12 月 26 日 · 今天")
        XCTAssertEqual(
            GrowthDailyDetailPolicy.headerTitle(date: BusinessDate(iso: "2026-12-25")!, today: today),
            "12 月 25 日 · 周五"
        )
        XCTAssertFalse(GrowthDailyDetailPolicy.showsSummaryButton(date: BusinessDate(iso: "2026-12-27")!, today: today, hasValidRecords: true))
        XCTAssertFalse(GrowthDailyDetailPolicy.showsSummaryButton(date: today, today: today, hasValidRecords: false))
        XCTAssertTrue(GrowthDailyDetailPolicy.showsSummaryButton(date: today, today: today, hasValidRecords: true))

        let pending = CheckInDetailItemDTO(
            planItemId: "p-rd",
            name: "阅读",
            status: "pending",
            completedAt: nil,
            result: nil,
            isBreakthrough: false,
            explained: false,
            completedLater: false,
            assignmentNote: nil
        )
        XCTAssertEqual(GrowthDailyDetailPolicy.planRowValue(pending), "待完成")

        let extras = GrowthDailyDetailPolicy.extraPracticeGroups(
            activities: [
                CheckInActivityDTO(id: "a1", activityTypeId: "piano", name: "钢琴", value: 20, unit: "分钟", completedAt: "2026-12-26T18:00:00+08:00", businessDate: today, source: "extra"),
                CheckInActivityDTO(id: "a2", activityTypeId: "piano", name: "钢琴", value: 20, unit: "分钟", completedAt: "2026-12-26T19:00:00+08:00", businessDate: today, source: "extra"),
                CheckInActivityDTO(id: "a3", activityTypeId: "juggling", name: "颠球", value: 12, unit: "个", completedAt: "2026-12-26T18:10:00+08:00", businessDate: today, source: "plan")
            ],
            planItems: [
                CheckInDetailItemDTO(planItemId: "p1", name: "颠球", status: "completed", completedAt: nil, result: ActivityResultDTO(value: 12, unit: "个"), isBreakthrough: false, explained: false, completedLater: false, assignmentNote: nil, activityTypeId: "juggling")
            ],
            catalog: []
        )
        XCTAssertEqual(extras.map { $0.name }, ["钢琴"])
        let parts = GrowthDailyDetailPolicy.extraScoreParts(group: extras[0], unit: "分钟", metricType: "minutes")
        XCTAssertEqual(parts.primary, "20 分钟 × 2")
        XCTAssertEqual(parts.total, "(共 40 分钟)")

        let reason = HomeIncompleteReasonDTO(id: "r1", targetItemIds: ["p-rd"], status: "active", version: 1, transcript: "今天去同学家玩了")
        XCTAssertEqual(GrowthDailyDetailPolicy.incompleteReasonCopy(reason), "她告诉爸爸：今天去同学家玩了")
        XCTAssertEqual(PersonalBestPolicy.gridColumnCount(recordCount: 4), 2)
        XCTAssertEqual(PersonalBestPolicy.gridColumnCount(recordCount: 5), 3)
        XCTAssertEqual(PersonalBestPolicy.metricLabel(metricType: "count"), "一次最多")
        XCTAssertEqual(PersonalBestPolicy.metricLabel(metricType: "minutes"), "单次最长")
        XCTAssertEqual(GrowthDailyDetailPolicy.dadNoteTitle(for: today, today: today), "爸爸留的话")
    }

    func testRealBackendCheckInDetailDecodesSnakeCaseActivitiesAndMissingPlanResult() throws {
        let json = """
        {
          "businessDate":"2026-12-26",
          "checkIn":{"status":"partial","plannedCount":2,"completedCount":1,"streakDays":1},
          "items":[
            {"planItemId":"p-jg","activityTypeId":"juggling-id","code":"juggling","name":"颠球","status":"completed","explained":false,"completedLater":false},
            {"planItemId":"p-rd","activityTypeId":"reading-id","code":"reading","name":"阅读","status":"pending","explained":false,"completedLater":false}
          ],
          "mandatory":[],
          "optional":[],
          "activities":[
            {"id":"r-jg","activity_type_id":"juggling-id","value":12,"unit":"个","completed_at":"2026-12-26T18:10:00+08:00","is_breakthrough":false,"version":1},
            {"id":"r-pn-1","activity_type_id":"piano-id","value":20,"unit":"分钟","completed_at":"2026-12-26T18:20:00+08:00","is_breakthrough":false,"version":1},
            {"id":"r-pn-2","activity_type_id":"piano-id","value":20,"unit":"分钟","completed_at":"2026-12-26T19:10:00+08:00","is_breakthrough":false,"version":1},
            {"id":"r-dn","activity_type_id":"dance-id","value":50,"unit":"分钟","completed_at":"2026-12-26T19:20:00+08:00","is_breakthrough":false,"version":1},
            {"id":"r-rp","activity_type_id":"rope-id","value":20,"unit":"个","completed_at":"2026-12-26T19:30:00+08:00","is_breakthrough":false,"version":1}
          ]
        }
        """.data(using: .utf8)!
        let detail = try JSONDecoder().decode(CheckInDetailDTO.self, from: json)
        XCTAssertEqual(detail.activities.map(\.activityTypeId), ["juggling-id", "piano-id", "piano-id", "dance-id", "rope-id"])
        XCTAssertNil(detail.activities.first?.name)
        XCTAssertNil(detail.activities.first?.source)
        XCTAssertEqual(detail.activities.first?.completedAt, "2026-12-26T18:10:00+08:00")
        XCTAssertNil(detail.resolvedItems.first?.result)

        let catalog = sampleCatalog()
        let records = [
            record(id: "r-jg", type: "juggling-id", name: "颠球", value: 12, unit: "个", source: "extra", date: "2026-12-26"),
            record(id: "r-pn-1", type: "piano-id", name: "钢琴", value: 20, unit: "分钟", source: "extra", date: "2026-12-26"),
            record(id: "r-pn-2", type: "piano-id", name: "钢琴", value: 20, unit: "分钟", source: "extra", date: "2026-12-26"),
            record(id: "r-dn", type: "dance-id", name: "舞蹈", value: 50, unit: "分钟", source: "extra", date: "2026-12-26"),
            record(id: "r-rp", type: "rope-id", name: "跳绳", value: 20, unit: "个", source: "extra", date: "2026-12-26")
        ]
        let activities = GrowthDailyDetailPolicy.enrichActivities(detail.activities, records: records, catalog: catalog)
        XCTAssertEqual(activities.map { GrowthDailyDetailPolicy.resolvedActivityName($0, catalog: catalog) }, ["颠球", "钢琴", "钢琴", "舞蹈", "跳绳"])

        let juggling = detail.resolvedItems[0]
        XCTAssertEqual(
            GrowthDailyDetailPolicy.planRowValue(juggling, activities: activities, catalog: catalog),
            "12 个"
        )
        XCTAssertEqual(
            GrowthDailyDetailPolicy.planRowValue(detail.resolvedItems[1], activities: activities, catalog: catalog),
            "待完成"
        )

        let extras = GrowthDailyDetailPolicy.extraPracticeGroups(
            activities: activities,
            planItems: detail.resolvedItems,
            catalog: catalog
        )
        XCTAssertEqual(Set(extras.map(\.name)), Set(["钢琴", "舞蹈", "跳绳"]))
        XCTAssertFalse(extras.contains(where: { $0.name == "颠球" || $0.name == "加练" }))
        let piano = extras.first { $0.name == "钢琴" }!
        XCTAssertEqual(piano.records.count, 2)
        let parts = GrowthDailyDetailPolicy.extraScoreParts(group: piano, unit: "分钟", metricType: "minutes")
        XCTAssertEqual(parts.primary, "20 分钟 × 2")
        XCTAssertEqual(parts.total, "(共 40 分钟)")
    }

    func testOptionalPlanCompletionIsNotDuplicatedIntoExtraPractice() throws {
        let json = """
        {
          "businessDate":"2026-12-25",
          "checkIn":{"status":"completed","plannedCount":1,"completedCount":1},
          "items":[
            {"planItemId":"p-rp-25","activityTypeId":"rope-id","code":"rope","name":"跳绳","status":"completed"}
          ],
          "mandatory":[],
          "optional":[],
          "activities":[
            {"id":"r-86","activity_type_id":"rope-id","value":86,"unit":"个","completed_at":"2026-12-25T08:42:00+08:00","is_breakthrough":false,"version":1},
            {"id":"r-120","activity_type_id":"rope-id","value":120,"unit":"个","completed_at":"2026-12-25T18:52:00+08:00","is_breakthrough":true,"version":1}
          ]
        }
        """.data(using: .utf8)!
        let detail = try JSONDecoder().decode(CheckInDetailDTO.self, from: json)
        let catalog = sampleCatalog()
        let records = [
            record(id: "r-86", type: "rope-id", name: "跳绳", value: 86, unit: "个", source: "extra", date: "2026-12-25"),
            record(id: "r-120", type: "rope-id", name: "跳绳", value: 120, unit: "个", source: "optional", date: "2026-12-25")
        ]
        let activities = GrowthDailyDetailPolicy.enrichActivities(detail.activities, records: records, catalog: catalog)
        XCTAssertEqual(
            GrowthDailyDetailPolicy.planRowValue(detail.resolvedItems[0], activities: activities, catalog: catalog),
            "120 个"
        )
        let extras = GrowthDailyDetailPolicy.extraPracticeGroups(
            activities: activities,
            planItems: detail.resolvedItems,
            catalog: catalog
        )
        XCTAssertEqual(extras.map(\.name), ["跳绳"])
        XCTAssertEqual(extras.first?.records.map(\.value), [86])
        XCTAssertEqual(extras.first?.records.map(\.source), ["extra"])
    }

    func testMissingActivityNameResolvesFromCatalogByTypeIdOrCode() throws {
        let catalog = sampleCatalog()
        let byId = CheckInActivityDTO(id: "a1", activityTypeId: "piano-id", value: 20, unit: "分钟", source: "extra")
        XCTAssertEqual(GrowthDailyDetailPolicy.resolvedActivityName(byId, catalog: catalog), "钢琴")

        let byCode = try JSONDecoder().decode(
            CheckInActivityDTO.self,
            from: Data(#"{"id":"a2","activityCode":"dance","value":50,"unit":"分钟","source":"extra"}"#.utf8)
        )
        XCTAssertEqual(GrowthDailyDetailPolicy.resolvedActivityName(byCode, catalog: catalog), "舞蹈")
        XCTAssertEqual(GrowthDailyDetailPolicy.catalogType(for: byCode, catalog: catalog)?.iconKey, "dance")
    }

    func testMandatorySourcePlanRecordStaysOutOfExtraPractice() {
        let catalog = sampleCatalog()
        let extras = GrowthDailyDetailPolicy.extraPracticeGroups(
            activities: [
                CheckInActivityDTO(id: "m1", activityTypeId: "reading-id", name: "阅读", value: nil, unit: nil, source: "mandatory"),
                CheckInActivityDTO(id: "e1", activityTypeId: "piano-id", value: 20, unit: "分钟", source: "extra")
            ],
            planItems: [
                CheckInDetailItemDTO(planItemId: "p-rd", name: "阅读", status: "completed", completedAt: nil, result: nil, isBreakthrough: false, explained: false, completedLater: false, assignmentNote: nil, activityTypeId: "reading-id", code: "reading")
            ],
            catalog: catalog
        )
        XCTAssertEqual(extras.map(\.name), ["钢琴"])
    }

    private func decodeHome(_ json: String) throws -> HomeDTO {
        try JSONDecoder().decode(HomeDTO.self, from: Data(json.utf8))
    }

    private func sampleCatalog() -> [ActivityTypeDTO] {
        [
            ActivityTypeDTO(id: "piano-id", code: "piano", name: "钢琴", category: "art", iconKey: "piano", metricType: "minutes", unit: "分钟", pbEnabled: true, softLimit: nil, hardLimit: nil, isPreset: true, isActive: true, version: 1),
            ActivityTypeDTO(id: "dance-id", code: "dance", name: "舞蹈", category: "sport", iconKey: "dance", metricType: "minutes", unit: "分钟", pbEnabled: true, softLimit: nil, hardLimit: nil, isPreset: true, isActive: true, version: 1),
            ActivityTypeDTO(id: "rope-id", code: "rope", name: "跳绳", category: "sport", iconKey: "rope", metricType: "count", unit: "个", pbEnabled: true, softLimit: nil, hardLimit: nil, isPreset: true, isActive: true, version: 1),
            ActivityTypeDTO(id: "juggling-id", code: "juggling", name: "颠球", category: "sport", iconKey: "juggling", metricType: "count", unit: "个", pbEnabled: true, softLimit: nil, hardLimit: nil, isPreset: true, isActive: true, version: 1),
            ActivityTypeDTO(id: "reading-id", code: "reading", name: "阅读", category: "study", iconKey: "reading", metricType: "minutes", unit: "分钟", pbEnabled: false, softLimit: nil, hardLimit: nil, isPreset: true, isActive: true, version: 1)
        ]
    }

    private func record(
        id: String,
        type: String,
        name: String,
        value: Int,
        unit: String,
        source: String,
        date: String
    ) -> ActivityRecordDTO {
        ActivityRecordDTO(
            id: id,
            activityTypeId: type,
            name: name,
            value: value,
            unit: unit,
            completedAt: "\(date)T18:00:00+08:00",
            businessDate: BusinessDate(iso: date)!,
            source: source,
            isBreakthrough: false,
            version: 1
        )
    }

    private func note(content: String?, hasAudio: Bool, date: String) -> DadNoteDTO {
        DadNoteDTO(
            id: "n-\(date)",
            targetDate: BusinessDate(iso: date)!,
            contentType: hasAudio ? (content == nil ? "VOICE" : "TEXT_VOICE") : "TEXT",
            content: content,
            hasAudio: hasAudio,
            audioMediaId: hasAudio ? "m1" : nil,
            durationSec: hasAudio ? 5 : nil,
            transcriptAvailable: false,
            transcript: nil,
            readAt: nil,
            playedAt: nil,
            version: 1
        )
    }
}
