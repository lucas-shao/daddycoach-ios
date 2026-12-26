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

    private func decodeHome(_ json: String) throws -> HomeDTO {
        try JSONDecoder().decode(HomeDTO.self, from: Data(json.utf8))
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
