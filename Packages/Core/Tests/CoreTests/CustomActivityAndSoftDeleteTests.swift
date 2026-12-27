import Algorithms
import Domain
import Wire
import XCTest

final class CustomActivityAndSoftDeleteTests: XCTestCase {
    func testCustomActivitiesKeepUniqueListIdentityAndLookup() {
        let drawing = customType(id: "01DRAWING00000000000000001", name: "画画")
        let calligraphy = customType(id: "01CALLIGRAPHY0000000000001", name: "书法")
        XCTAssertEqual(drawing.code, "custom")
        XCTAssertEqual(calligraphy.code, "custom")
        XCTAssertNotEqual(
            ActivityTypeIdentity.listIdentity(for: drawing),
            ActivityTypeIdentity.listIdentity(for: calligraphy)
        )
        XCTAssertEqual(
            Set([drawing, calligraphy].map { ActivityTypeIdentity.listIdentity(for: $0) }).count,
            2
        )

        let catalog = [drawing, calligraphy]
        XCTAssertNil(ActivityTypeIdentity.catalogEntry(matching: "custom", in: catalog))
        XCTAssertEqual(ActivityTypeIdentity.catalogEntry(matching: drawing.id, in: catalog)?.name, "画画")
        XCTAssertEqual(ActivityTypeIdentity.catalogEntry(matching: calligraphy.id, in: catalog)?.name, "书法")
        XCTAssertEqual(ActivityTypeIdentity.navigationId(for: calligraphy), calligraphy.id)
        XCTAssertEqual(ActivityTypePolicy.recordableTypes(catalog).map(\.name).sorted(), ["书法", "画画"])
    }

    func testLegacyPresetCodeLookupStillWorksWhenIdIsAbsent() {
        let piano = ActivityTypeDTO(
            id: "",
            code: "piano",
            name: "钢琴",
            category: "interest",
            iconKey: "piano",
            metricType: "minutes",
            unit: "分钟",
            pbEnabled: true,
            softLimit: 120,
            hardLimit: 1440,
            isPreset: true,
            isActive: true,
            version: 1
        )
        XCTAssertEqual(ActivityTypeIdentity.catalogEntry(matching: "piano", in: [piano])?.name, "钢琴")
        XCTAssertEqual(ActivityTypeIdentity.listIdentity(for: piano), "piano")
    }

    func testSoftDeletedPianoKeepsHomeUnitAndPersonalBestDurationLabel() throws {
        let recordJSON = """
        {"id":"r-pn","activityTypeId":"01PIANO0000000000000000001","name":"钢琴","value":20,"unit":"分钟","completedAt":"2026-12-26T18:20:00+08:00","businessDate":"2026-12-26","source":"plan","isBreakthrough":false,"version":1}
        """.data(using: .utf8)!
        let record = try JSONDecoder().decode(ActivityRecordDTO.self, from: recordJSON)
        XCTAssertEqual(record.unit, "分钟")
        XCTAssertNil(record.metricType)

        let group = HomeActivityGroup(
            activityTypeId: record.activityTypeId,
            name: "钢琴",
            records: [record],
            totalValue: 20,
            showsBreakthrough: false,
            hasPendingRecord: false
        )
        XCTAssertEqual(HomeV6Policy.scoreCaption(group: group, unit: nil, metricType: nil), "20 分钟")
        XCTAssertNotEqual(HomeV6Policy.scoreCaption(group: group, unit: nil, metricType: nil), "20")

        let pbJSON = """
        {"activityTypeId":"01PIANO0000000000000000001","name":"钢琴","unit":"分钟","bestValue":20,"achievedAt":"2026-12-26T18:20:00+08:00","recordId":"pb-pn"}
        """.data(using: .utf8)!
        let item = try JSONDecoder().decode(PersonalBestItemDTO.self, from: pbJSON)
        XCTAssertEqual(item.unit, "分钟")
        XCTAssertNil(item.metricType)
        XCTAssertEqual(PersonalBestPolicy.metricLabel(for: item, catalogType: nil), "单次最长")
        XCTAssertNotEqual(PersonalBestPolicy.metricLabel(for: item, catalogType: nil), "一次最多")
        XCTAssertEqual(PersonalBestPolicy.metricLabel(metricType: nil, unit: "分钟"), "单次最长")
        XCTAssertEqual(ActivityMetricDisplayPolicy.inferredMetricType(unit: "小时"), "minutes")
        XCTAssertEqual(ActivityMetricDisplayPolicy.inferredMetricType(unit: "min"), "minutes")
        XCTAssertEqual(ActivityMetricDisplayPolicy.inferredMetricType(unit: "个"), "count")
    }

    func testInactiveCatalogMetadataIsRetainedWhenRefreshOmitsDeletedType() {
        let piano = ActivityTypeDTO(
            id: "01PIANO0000000000000000001",
            code: "piano",
            name: "钢琴",
            category: "interest",
            iconKey: "piano",
            metricType: "minutes",
            unit: "分钟",
            pbEnabled: true,
            softLimit: 120,
            hardLimit: 1440,
            isPreset: true,
            isActive: false,
            version: 2
        )
        let rope = ActivityTypeDTO(
            id: "01ROPE00000000000000000001",
            code: "rope",
            name: "跳绳",
            category: "sport",
            iconKey: "rope",
            metricType: "count",
            unit: "个",
            pbEnabled: true,
            softLimit: 1000,
            hardLimit: 99999,
            isPreset: true,
            isActive: true,
            version: 1
        )
        let retained = ActivityTypeIdentity.retainingKnownMetadata(fetched: [rope], previous: [piano, rope])
        XCTAssertEqual(retained.first(where: { $0.id == piano.id })?.unit, "分钟")
        XCTAssertEqual(retained.first(where: { $0.id == piano.id })?.metricType, "minutes")
        XCTAssertEqual(retained.first(where: { $0.id == piano.id })?.isActive, false)
        XCTAssertFalse(ActivityTypePolicy.recordableTypes(retained).contains(where: { $0.id == piano.id }))
    }

    func testRealBackendOmittingSoftDeletedPianoForcesInactiveAndHidesPickers() {
        var cachedPiano = ActivityTypeDTO(
            id: "01PIANO0000000000000000001",
            code: "piano",
            name: "钢琴",
            category: "interest",
            iconKey: "piano",
            metricType: "minutes",
            unit: "分钟",
            pbEnabled: true,
            softLimit: 120,
            hardLimit: 1440,
            isPreset: true,
            isActive: true,
            version: 1,
            sortOrder: 10
        )
        cachedPiano.isActive = true
        let rope = ActivityTypeDTO(
            id: "01ROPE00000000000000000001",
            code: "rope",
            name: "跳绳",
            category: "sport",
            iconKey: "rope",
            metricType: "count",
            unit: "个",
            pbEnabled: true,
            softLimit: 1000,
            hardLimit: 99999,
            isPreset: true,
            isActive: true,
            version: 1,
            sortOrder: 20
        )
        let drawing = customType(id: "01DRAWING00000000000000001", name: "画画")
        let calligraphy = customType(id: "01CSTM00000000000000000001", name: "书法")

        // 真实后端 GET /activity-types 只返回启用项，软删除后的「钢琴」不会出现在响应里。
        let remoteActiveOnly = [rope, drawing, calligraphy]
        let merged = ActivityTypeIdentity.retainingKnownMetadata(
            fetched: remoteActiveOnly,
            previous: [cachedPiano, rope, drawing, calligraphy]
        )
        let retainedPiano = merged.first(where: { $0.id == cachedPiano.id })
        XCTAssertEqual(retainedPiano?.name, "钢琴")
        XCTAssertEqual(retainedPiano?.unit, "分钟")
        XCTAssertEqual(retainedPiano?.metricType, "minutes")
        XCTAssertEqual(retainedPiano?.iconKey, "piano")
        XCTAssertEqual(retainedPiano?.sortOrder, 10)
        XCTAssertEqual(retainedPiano?.isActive, false)
        XCTAssertNotEqual(retainedPiano?.isActive, true)

        XCTAssertFalse(ActivityTypePolicy.catalogForManagement(merged).contains(where: { $0.name == "钢琴" }))
        XCTAssertFalse(ActivityTypePolicy.recordableTypes(merged).contains(where: { $0.name == "钢琴" }))
        XCTAssertFalse(ActivityVisibilityPolicy.selectablePlanTypes(merged).contains(where: { $0.name == "钢琴" }))
        XCTAssertEqual(
            ActivityTypePolicy.recordableTypes(merged).map(\.name).sorted(),
            ["书法", "画画", "跳绳"]
        )
        XCTAssertTrue(ActivityTypePolicy.recordableTypes(merged).contains(where: { $0.id == calligraphy.id }))
    }

    func testRemovedWeeklyPlanItemsAreHiddenAfterSoftDelete() throws {
        let json = """
        [
          {"id":"w-en","activityTypeId":"01ENGDDAYY0000000000000001","code":"english_daily","name":"英语","requirementType":"MANDATORY","displayOrder":1,"status":"pending","locked":false},
          {"id":"w-pn","activityTypeId":"01PIANO0000000000000000001","code":"piano","name":"钢琴","requirementType":"MANDATORY","displayOrder":2,"status":"removed","locked":false}
        ]
        """.data(using: .utf8)!
        let items = try JSONDecoder().decode([WeeklyPlanItemDTO].self, from: json)
        XCTAssertEqual(items.map(\.status), ["pending", "removed"])
        XCTAssertEqual(ActivityVisibilityPolicy.visibleWeeklyItems(items).map(\.name), ["英语"])
        XCTAssertFalse(ActivityVisibilityPolicy.visibleWeeklyItems(items).contains(where: { $0.name == "钢琴" }))

        let day = WeeklyPlanDayDTO(
            businessDate: BusinessDate(iso: "2026-12-28")!,
            editable: true,
            isRestDay: false,
            items: items
        )
        XCTAssertEqual(WeeklyPlanDraftPolicy.draftItems(from: day).map(\.name), ["英语"])
    }

    func testActivityTypesEndpointDoesNotRequireIncludeInactive() {
        let activeOnly = Endpoints.activityTypes()
        XCTAssertEqual(activeOnly.path, "/activity-types")
        XCTAssertTrue(activeOnly.query.isEmpty)
        XCTAssertNil(activeOnly.query["includeInactive"])
    }

    func testGrowthCatalogLookupDoesNotCollapseCustomCodes() {
        let drawing = customType(id: "01DRAWING00000000000000001", name: "画画")
        let calligraphy = customType(id: "01CALLIGRAPHY0000000000001", name: "书法")
        let catalog = [drawing, calligraphy]
        XCTAssertEqual(
            GrowthDailyDetailPolicy.catalogType(activityTypeId: calligraphy.id, code: "custom", name: "书法", catalog: catalog)?.id,
            calligraphy.id
        )
        XCTAssertNil(
            GrowthDailyDetailPolicy.catalogType(activityTypeId: nil, code: "custom", name: nil, catalog: catalog)
        )
        XCTAssertEqual(
            GrowthDailyDetailPolicy.catalogType(activityTypeId: nil, code: "custom", name: "画画", catalog: catalog)?.id,
            drawing.id
        )
    }

    private func customType(id: String, name: String) -> ActivityTypeDTO {
        ActivityTypeDTO(
            id: id,
            code: "custom",
            name: name,
            category: "custom",
            iconKey: "paint",
            metricType: "minutes",
            unit: "分钟",
            pbEnabled: true,
            softLimit: 120,
            hardLimit: 1440,
            isPreset: false,
            isActive: true,
            version: 1
        )
    }
}
