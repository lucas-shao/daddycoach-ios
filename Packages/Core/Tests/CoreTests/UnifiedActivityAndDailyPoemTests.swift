import Algorithms
import Domain
import Wire
import XCTest

final class UnifiedActivityAndDailyPoemTests: XCTestCase {
    func testUnifiedManagementCatalogIsActiveSortedAndHidesPresetCustomSplit() {
        let types = [
            sampleType(id: "dance", name: "舞蹈", isPreset: true, isActive: true, sortOrder: 30, metric: "minutes", unit: "分钟"),
            sampleType(id: "custom", name: "书法", isPreset: false, isActive: true, sortOrder: 70, metric: "count", unit: "次"),
            sampleType(id: "piano", name: "钢琴", isPreset: true, isActive: true, sortOrder: 10, metric: "minutes", unit: "分钟"),
            sampleType(id: "gone", name: "停用项", isPreset: true, isActive: false, sortOrder: 5, metric: "minutes", unit: "分钟"),
            sampleType(id: "rope", name: "跳绳", isPreset: true, isActive: true, sortOrder: 20, metric: "count", unit: "个")
        ]
        let catalog = ActivityTypePolicy.catalogForManagement(types)
        XCTAssertEqual(catalog.map(\.name), ["钢琴", "跳绳", "舞蹈", "书法"])
        XCTAssertTrue(catalog.allSatisfy(\.isActive))
        XCTAssertEqual(ActivityTypePolicy.recordableTypes(types).map(\.name), ["钢琴", "跳绳", "舞蹈", "书法"])
        XCTAssertEqual(ActivityTypePolicy.deleteConfirmMessage, "删除后将从我的项目、周计划和记一下中隐藏，但不会影响历史打卡记录和个人最佳")
    }

    func testPatchAndDeleteActivityTypeContractIncludesSortOrderAndVersionQuery() throws {
        let patch = try Endpoints.patchActivityType(
            id: "01PIANO0000000000000000001",
            body: PatchActivityTypeRequest(
                version: 3,
                name: "钢琴课",
                iconKey: "music",
                sortOrder: 10,
                metricType: "minutes",
                unit: "分钟"
            )
        )
        XCTAssertEqual(patch.method, "PATCH")
        XCTAssertEqual(patch.path, "/activity-types/01PIANO0000000000000000001")
        let body = String(data: patch.body ?? Data(), encoding: .utf8) ?? ""
        XCTAssertTrue(body.contains("\"version\":3"))
        XCTAssertTrue(body.contains("\"name\":\"钢琴课\""))
        XCTAssertTrue(body.contains("\"iconKey\":\"music\""))
        XCTAssertTrue(body.contains("\"sortOrder\":10"))
        XCTAssertTrue(body.contains("\"metricType\":\"minutes\""))
        XCTAssertTrue(body.contains("\"unit\":\"分钟\""))

        let delete = Endpoints.deleteActivityType(id: "01PIANO0000000000000000001", version: 4)
        XCTAssertEqual(delete.method, "DELETE")
        XCTAssertEqual(delete.path, "/activity-types/01PIANO0000000000000000001")
        XCTAssertEqual(delete.query["version"], "4")
        let request = RequestFactory.make(endpoint: delete, deviceToken: "tok", idempotencyKey: "del-type-1")
        XCTAssertEqual(request.headers["Idempotency-Key"], "del-type-1")
        XCTAssertEqual(request.query["version"], "4")
    }

    func testDecodeActivityTypeSortOrderAndSoftDeletedSnapshot() throws {
        let json = """
        {"id":"01JTYPE","code":"piano","name":"钢琴","category":"interest","iconKey":"piano","metricType":"minutes","unit":"分钟","pbEnabled":true,"softLimit":120,"hardLimit":1440,"isPreset":true,"isActive":false,"sortOrder":10,"version":2}
        """.data(using: .utf8)!
        let dto = try JSONDecoder().decode(ActivityTypeDTO.self, from: json)
        XCTAssertEqual(dto.sortOrder, 10)
        XCTAssertFalse(dto.isActive)
        XCTAssertTrue(dto.isPreset)

        let legacy = """
        {"id":"01JTYPE","code":"rope","name":"跳绳","category":"sport","iconKey":"rope","metricType":"count","unit":"个","pbEnabled":true,"softLimit":1000,"hardLimit":99999,"isPreset":true,"isActive":true,"version":1}
        """.data(using: .utf8)!
        let old = try JSONDecoder().decode(ActivityTypeDTO.self, from: legacy)
        XCTAssertEqual(old.sortOrder, 0)
    }

    func testDailyPoemGreetingFieldsDecodeAndHomeCopy() throws {
        XCTAssertEqual(HomeV6Policy.quoteTitle, "每日一诗")
        XCTAssertFalse(HomeV6Policy.quoteTitle.contains("今天的一句话"))
        let json = """
        {"date":"2026-12-27","greetingText":"跳绳计数时大声数出来，比较不容易乱。","quoteText":"六出飞花入户时，坐看青竹变琼枝。","quoteAuthor":"唐·高骈《对雪》","funnyTwist":"六瓣雪花飘进窗前，坐在屋里看着翠绿的竹子慢慢变成一片银白，冬天也悄悄变得浪漫起来。","source":"FALLBACK_BANK"}
        """.data(using: .utf8)!
        let greeting = try JSONDecoder().decode(GreetingDTO.self, from: json)
        XCTAssertEqual(greeting.quoteText, "六出飞花入户时，坐看青竹变琼枝。")
        XCTAssertEqual(greeting.quoteAuthor, "唐·高骈《对雪》")
        XCTAssertTrue(greeting.funnyTwist.contains("六瓣雪花"))
        XCTAssertTrue(HomeV6Policy.showsQuoteAuthor(greeting.quoteAuthor))
    }

    func testDailyPoemLongAppreciationQuoteAndAuthorStayIntact() {
        let quote = "六出飞花入户时，坐看青竹变琼枝。如今好上高楼望，盖尽人间恶路岐。"
        let author = "唐·高骈《对雪》全诗出处"
        let appreciation = "六瓣雪花飘进窗前，坐在屋里看着翠绿的竹子慢慢变成一片银白，冬天也悄悄变得浪漫起来。"
        XCTAssertGreaterThanOrEqual(appreciation.count, 40)
        XCTAssertLessThanOrEqual(appreciation.count, 50)
        XCTAssertEqual(HomeV6Policy.trimmedQuoteField(quote), quote)
        XCTAssertEqual(HomeV6Policy.trimmedQuoteField(author), author)
        XCTAssertEqual(HomeV6Policy.trimmedQuoteField(appreciation), appreciation)
        XCTAssertFalse(appreciation.contains("…"))
        XCTAssertFalse(appreciation.contains("..."))
        XCTAssertTrue(HomeV6Policy.showsQuoteAuthor(author))
    }

    func testStateConflictWithoutChineseFallsBackToFriendlyCopy() {
        let raw = APIError.http(status: 409, code: "STATE_CONFLICT", message: "conflict", payload: nil, requestId: nil)
        XCTAssertEqual(ActivityTypeErrorPolicy.userMessage(for: raw), ActivityTypeErrorPolicy.stateConflict)
        XCTAssertFalse(ActivityTypeErrorPolicy.userMessage(for: raw).contains("STATE_CONFLICT"))
    }

    private func sampleType(
        id: String,
        name: String,
        isPreset: Bool,
        isActive: Bool,
        sortOrder: Int,
        metric: String,
        unit: String
    ) -> ActivityTypeDTO {
        ActivityTypeDTO(
            id: id,
            code: id,
            name: name,
            category: isPreset ? "interest" : "custom",
            iconKey: "star",
            metricType: metric,
            unit: unit,
            pbEnabled: true,
            softLimit: 120,
            hardLimit: 1440,
            isPreset: isPreset,
            isActive: isActive,
            version: 1,
            sortOrder: sortOrder
        )
    }
}
