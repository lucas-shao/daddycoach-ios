import Algorithms
import Domain
import Wire
import XCTest

final class GrowthAndActivityPagesTests: XCTestCase {
    func testActivityTypeListAndCreateBodiesMatchContract() throws {
        let list = Endpoints.activityTypes()
        XCTAssertEqual(list.method, "GET")
        XCTAssertEqual(list.path, "/activity-types")
        let listRequest = RequestFactory.make(endpoint: list, deviceToken: "device-token", idempotencyKey: nil)
        XCTAssertEqual(listRequest.headers["Authorization"], "Bearer device-token")
        XCTAssertNil(listRequest.headers["Idempotency-Key"])

        let created = try Endpoints.createActivityType(
            CreateActivityTypeRequest(name: "书法", iconKey: "brush", metricType: "minutes", unit: "分钟")
        )
        XCTAssertEqual(created.method, "POST")
        XCTAssertEqual(created.path, "/activity-types")
        let createBody = String(data: created.body ?? Data(), encoding: .utf8) ?? ""
        XCTAssertTrue(createBody.contains("\"name\":\"书法\""))
        XCTAssertTrue(createBody.contains("\"iconKey\":\"brush\""))
        XCTAssertTrue(createBody.contains("\"metricType\":\"minutes\""))
        XCTAssertTrue(createBody.contains("\"unit\":\"分钟\""))
        let createRequest = RequestFactory.make(endpoint: created, deviceToken: "device-token", idempotencyKey: "create-1")
        XCTAssertEqual(createRequest.headers["Authorization"], "Bearer device-token")
        XCTAssertEqual(createRequest.headers["Idempotency-Key"], "create-1")

        let completion = try Endpoints.createActivityType(
            CreateActivityTypeRequest(name: "整理书包", iconKey: "star", metricType: "completion", unit: nil)
        )
        let completionBody = String(data: completion.body ?? Data(), encoding: .utf8) ?? ""
        XCTAssertFalse(completionBody.contains("\"unit\""))
    }

    func testPatchActivityTypeOmitsNilFieldsAndKeepsVersion() throws {
        let endpoint = try Endpoints.patchActivityType(
            id: "type-1",
            body: PatchActivityTypeRequest(version: 3, name: "练字", iconKey: "pencil", isActive: false, removeFutureItems: true)
        )
        XCTAssertEqual(endpoint.method, "PATCH")
        XCTAssertEqual(endpoint.path, "/activity-types/type-1")
        let body = String(data: endpoint.body ?? Data(), encoding: .utf8) ?? ""
        XCTAssertTrue(body.contains("\"version\":3"))
        XCTAssertTrue(body.contains("\"name\":\"练字\""))
        XCTAssertTrue(body.contains("\"iconKey\":\"pencil\""))
        XCTAssertTrue(body.contains("\"isActive\":false"))
        XCTAssertTrue(body.contains("\"removeFutureItems\":true"))

        let partial = try Endpoints.patchActivityType(
            id: "type-1",
            body: PatchActivityTypeRequest(version: 4, isActive: true)
        )
        let partialBody = String(data: partial.body ?? Data(), encoding: .utf8) ?? ""
        XCTAssertTrue(partialBody.contains("\"version\":4"))
        XCTAssertTrue(partialBody.contains("\"isActive\":true"))
        XCTAssertFalse(partialBody.contains("\"name\""))
        XCTAssertFalse(partialBody.contains("\"iconKey\""))
    }

    func testDecodeActivityTypeCatalogItem() throws {
        let json = """
        {"id":"01JTYPE","code":"rope","name":"跳绳","category":"sport","iconKey":"rope","metricType":"count","unit":"个","pbEnabled":true,"softLimit":1000,"hardLimit":99999,"isPreset":true,"isActive":true,"version":1}
        """.data(using: .utf8)!
        let dto = try JSONDecoder().decode(ActivityTypeDTO.self, from: json)
        XCTAssertEqual(dto.iconKey, "rope")
        XCTAssertEqual(dto.metricType, "count")
        XCTAssertEqual(dto.unit, "个")
        XCTAssertTrue(dto.isPreset)
        XCTAssertTrue(dto.pbEnabled)
    }

    func testActivityTypeNameUnitAndLimitRules() {
        let existing = [
            sampleType(id: "1", name: "书法", isPreset: false, isActive: true),
            sampleType(id: "2", name: "跳绳", isPreset: true, isActive: true)
        ]
        XCTAssertEqual(ActivityTypePolicy.validateName("  ", existing: existing), "先给这个项目起个名字吧")
        XCTAssertEqual(ActivityTypePolicy.validateName("这是一个超过十二个字的名字啊", existing: existing), "项目名称需要 1 到 12 个字")
        XCTAssertEqual(ActivityTypePolicy.validateName("数学", existing: existing), "数学和英文有专门的学习流程，不能再用这个名字")
        XCTAssertEqual(ActivityTypePolicy.validateName("英文", existing: existing), "数学和英文有专门的学习流程，不能再用这个名字")
        XCTAssertNil(ActivityTypePolicy.validateName("英语", existing: existing))
        XCTAssertNil(ActivityTypePolicy.validateName("阅读", existing: existing))
        XCTAssertEqual(ActivityTypePolicy.validateName("书法", existing: existing), "已经有同名项目了，可以直接用原来的")
        XCTAssertNil(ActivityTypePolicy.validateName("书法", existing: existing, excludingId: "1"))
        XCTAssertEqual(ActivityTypePolicy.unit(for: "minutes", preferred: "个"), "分钟")
        XCTAssertEqual(ActivityTypePolicy.unit(for: "count", preferred: "次"), "次")
        XCTAssertNil(ActivityTypePolicy.unit(for: "completion", preferred: "个"))
        XCTAssertFalse(ActivityTypePolicy.canChangeUnit(isPreset: false, hasRecords: true))
        XCTAssertTrue(ActivityTypePolicy.canChangeUnit(isPreset: true, hasRecords: false))
        XCTAssertTrue(ActivityTypePolicy.unitProtectionMessage(hasRecords: true).contains("历史记录"))
        XCTAssertEqual(ActivityTypePolicy.unitCaption(metricType: "minutes", unit: "分钟"), "按分钟记录")
        XCTAssertEqual(ActivityTypePolicy.unitCaption(metricType: "count", unit: "个"), "按次数（个）记录")
        XCTAssertEqual(ActivityTypePolicy.unitCaption(metricType: "count", unit: "次"), "按次记录")
        XCTAssertFalse(ActivityTypePolicy.unitCaption(metricType: "minutes", unit: "分钟").contains("分钟 · 分钟"))

        var many: [ActivityTypeDTO] = []
        for index in 0..<12 {
            many.append(sampleType(id: "c\(index)", name: "项目\(index)", isPreset: false, isActive: true))
        }
        XCTAssertFalse(ActivityTypePolicy.canCreateCustom(many))
        XCTAssertTrue(ActivityTypePolicy.createLimitMessage().contains("12"))
    }

    func testActivityTypeBusinessErrorsAreNotReportedAsNetwork() {
        let duplicate = APIError.http(status: 409, code: "NAME_TAKEN", message: "已经有同名项目了，可以直接用原来的", payload: nil, requestId: "r")
        XCTAssertEqual(ActivityTypeErrorPolicy.userMessage(for: duplicate), "已经有同名项目了，可以直接用原来的")
        XCTAssertTrue(ActivityTypeErrorPolicy.isBusinessFailure(duplicate))

        let limit = APIError.http(status: 409, code: "CUSTOM_TYPE_LIMIT", message: "limit", payload: nil, requestId: nil)
        XCTAssertEqual(ActivityTypeErrorPolicy.userMessage(for: limit), ActivityTypeErrorPolicy.customLimit)

        let unit = APIError.http(status: 409, code: "UNIT_LOCKED", message: "unit locked", payload: nil, requestId: nil)
        XCTAssertEqual(ActivityTypeErrorPolicy.userMessage(for: unit), ActivityTypeErrorPolicy.unitLocked)

        let state = APIError.http(status: 409, code: "STATE_CONFLICT", message: "已有记录的项目不能修改记录方式或单位", payload: nil, requestId: nil)
        XCTAssertEqual(ActivityTypeErrorPolicy.userMessage(for: state), "已有记录的项目不能修改记录方式或单位")
        XCTAssertTrue(ActivityTypeErrorPolicy.isBusinessFailure(state))

        let network = APIError.transport("offline")
        XCTAssertEqual(ActivityTypeErrorPolicy.userMessage(for: network), ActivityTypeErrorPolicy.networkUnavailable)
        XCTAssertFalse(ActivityTypeErrorPolicy.isBusinessFailure(network))
    }

    func testCheckInDetailDecodesContractShapeAndHidesBlankTranscript() throws {
        let json = """
        {
          "businessDate": "2026-12-22",
          "checkIn": { "status": "completed", "checkedInAt": "2026-12-22T19:20:00+08:00", "plannedCount": 3, "completedCount": 3, "streakDays": 4 },
          "mandatory": [ { "planItemId": "p1", "name": "钢琴", "status": "completed", "completedAt": "2026-12-22T18:28:00+08:00", "result": { "value": 25, "unit": "分钟" }, "isBreakthrough": false, "explained": false, "completedLater": false } ],
          "optional": [ { "planItemId": "p2", "name": "舞蹈", "assignmentNote": "从选择池抽到 · 没有换过", "status": "completed" } ],
          "activities": [ { "id": "r1", "activityTypeId": "rope", "value": 120, "unit": "个", "completedAt": "2026-12-22T18:52:00+08:00", "businessDate": "2026-12-22", "source": "optional", "isBreakthrough": true, "version": 1 } ],
          "challenge": { "total": 2, "completed": 1 },
          "dadNote": { "id": "n1", "targetDate": "2026-12-22", "contentType": "TEXT_VOICE", "content": "跳绳刷新了个人最佳", "hasAudio": true, "audioMediaId": "m1", "durationSec": 6, "transcriptAvailable": true, "transcript": "   ", "readAt": null, "playedAt": null, "version": 1 }
        }
        """.data(using: .utf8)!
        let detail = try JSONDecoder().decode(CheckInDetailDTO.self, from: json)
        XCTAssertEqual(detail.checkIn.checkedInAt, "2026-12-22T19:20:00+08:00")
        XCTAssertEqual(detail.mandatory.first?.result?.value, 25)
        XCTAssertEqual(detail.optional.first?.assignmentNote, "从选择池抽到 · 没有换过")
        XCTAssertEqual(detail.activities.first?.isBreakthrough, true)
        XCTAssertEqual(detail.challenge?.total, 2)
        XCTAssertEqual(detail.dadNote?.showsTranscript, false)
        XCTAssertEqual(GrowthDailyDetailPolicy.clockCaption(detail.checkIn.checkedInAt), "19:20")
        XCTAssertEqual(GrowthDailyDetailPolicy.planProgressCaption(planned: 3, completed: 3), "已完成 3/3 项")
        XCTAssertEqual(detail.resolvedItems.map(\.name), ["钢琴", "舞蹈"])
        XCTAssertEqual(GrowthDailyDetailPolicy.incompleteSummary(mandatory: detail.mandatory, optional: [
            CheckInDetailItemDTO(planItemId: "x", name: "英文", status: "pending", completedAt: nil, result: nil, isBreakthrough: false, explained: true, completedLater: false, assignmentNote: nil)
        ]), "英文 · 已说明原因")
    }

    func testActivityHistoryQueryWindowFilterAndSort() {
        let today = BusinessDate(iso: "2026-12-23")!
        let window = ActivityHistoryPolicy.window(endingOn: today)
        XCTAssertEqual(window.to.iso, "2026-12-23")
        XCTAssertEqual(window.from.iso, "2026-11-24")

        let endpoint = Endpoints.activityRecords(
            activityTypeId: "rope",
            from: window.from.iso,
            to: window.to.iso,
            limit: ActivityHistoryPolicy.pageLimit,
            cursor: "abc"
        )
        XCTAssertEqual(endpoint.path, "/activity-records")
        XCTAssertEqual(endpoint.query["activityTypeId"], "rope")
        XCTAssertEqual(endpoint.query["from"], "2026-11-24")
        XCTAssertEqual(endpoint.query["to"], "2026-12-23")
        XCTAssertEqual(endpoint.query["limit"], "100")
        XCTAssertEqual(endpoint.query["cursor"], "abc")

        let records = [
            sampleRecord(id: "a", type: "piano", date: "2026-12-22", at: "2026-12-22T18:35:00+08:00"),
            sampleRecord(id: "b", type: "rope", date: "2026-12-23", at: "2026-12-23T18:28:00+08:00"),
            sampleRecord(id: "c", type: "rope", date: "2026-12-22", at: "2026-12-22T18:52:00+08:00")
        ]
        let filtered = ActivityHistoryPolicy.filtered(records, activityTypeId: "rope")
        XCTAssertEqual(filtered.map(\.id), ["b", "c"])
        XCTAssertEqual(ActivityHistoryPolicy.sorted(records).map(\.id), ["b", "c", "a"])
        XCTAssertEqual(ActivityHistoryPolicy.dateCaption(BusinessDate(iso: "2026-12-23")!, today: today), "今天 12.23")
        XCTAssertEqual(ActivityHistoryPolicy.scoreCaption(value: 25, unit: "分钟", metricType: "minutes"), "25 分钟")
    }

    func testPatchAndDeleteActivityRecordContract() throws {
        let patch = try Endpoints.patchActivityRecord(
            id: "rec-1",
            body: PatchActivityRecordRequest(version: 2, value: 120, outlierConfirmToken: nil)
        )
        XCTAssertEqual(patch.method, "PATCH")
        XCTAssertEqual(patch.path, "/activity-records/rec-1")
        let body = String(data: patch.body ?? Data(), encoding: .utf8) ?? ""
        XCTAssertTrue(body.contains("\"version\":2"))
        XCTAssertTrue(body.contains("\"value\":120"))
        XCTAssertTrue(body.contains("\"outlierConfirmToken\":null"))

        let delete = Endpoints.deleteActivityRecord(id: "rec-1", version: 2)
        XCTAssertEqual(delete.method, "DELETE")
        XCTAssertEqual(delete.path, "/activity-records/rec-1")
        XCTAssertEqual(delete.query["version"], "2")
        let request = RequestFactory.make(endpoint: delete, deviceToken: "tok", idempotencyKey: "del-1")
        XCTAssertEqual(request.headers["Idempotency-Key"], "del-1")
        XCTAssertEqual(request.headers["Authorization"], "Bearer tok")
    }

    func testPersonalBestDecodeEmptyCopyAndImprovement() throws {
        let json = """
        {"items":[
          {"activityTypeId":"rope","name":"跳绳","unit":"个","bestValue":120,"achievedAt":"2026-12-22T18:52:00+08:00","recordId":"r1","recentEvents":[{"newValue":120,"previousValue":114,"delta":6,"achievedAt":"2026-12-22T18:52:00+08:00"}]},
          {"activityTypeId":"custom-1","name":"书法","bestValue":null}
        ]}
        """.data(using: .utf8)!
        let page = try JSONDecoder().decode(PageDTO<PersonalBestItemDTO>.self, from: json)
        XCTAssertEqual(page.items[0].bestValue, 120)
        XCTAssertEqual(PersonalBestPolicy.scoreCaption(page.items[0]), "120 个")
        XCTAssertEqual(PersonalBestPolicy.scoreCaption(page.items[1]), ProductCopy.firstPBEmpty)
        XCTAssertEqual(PersonalBestPolicy.emptyCopy, "记下第一次，就会出现在这里")
        XCTAssertEqual(PersonalBestPolicy.achievedCaption("2026-12-22T18:52:00+08:00"), "2026 年 12 月 22 日 达到")
        XCTAssertEqual(PersonalBestPolicy.achievedCaption("2026-12-26T18:10:00+08:00"), "2026 年 12 月 26 日 达到")
        XCTAssertTrue(PersonalBestPolicy.cardsAreDisplayOnly)
        XCTAssertEqual(
            PersonalBestPolicy.improvementCaption(previousValue: 114, newValue: 120, delta: 6, unit: "个"),
            "比上次多 6 个"
        )
        XCTAssertEqual(PersonalBestPolicy.resolvedDelta(previousValue: 108, newValue: 114, delta: nil), 6)
    }

    func testPersonalBestEventsDecodePageAndArray() throws {
        let pageJSON = """
        {"items":[{"id":"e1","previousValue":114,"newValue":120,"delta":6,"achievedAt":"2026-12-22T18:52:00+08:00"}],"nextCursor":null}
        """.data(using: .utf8)!
        let page = try JSONDecoder().decode(PersonalBestEventsDTO.self, from: pageJSON)
        XCTAssertEqual(page.items.first?.newValue, 120)

        let arrayJSON = """
        [{"previousValue":108,"newValue":114,"delta":6,"achievedAt":"2026-12-19T18:15:00+08:00"}]
        """.data(using: .utf8)!
        let array = try JSONDecoder().decode(PersonalBestEventsDTO.self, from: arrayJSON)
        XCTAssertEqual(array.items.first?.previousValue, 108)

        let endpoint = Endpoints.personalBestEvents(typeId: "rope")
        XCTAssertEqual(endpoint.path, "/personal-bests/rope/events")

        let attached = PersonalBestPolicy.attachingType(array.items, activityTypeId: "rope", name: "跳绳", unit: "个")
        XCTAssertEqual(attached.first?.name, "跳绳")
        XCTAssertEqual(PersonalBestPolicy.sortedEvents(page.items + array.items).first?.newValue, 120)
    }

    func testDadNoteTranscriptRequiresAvailableAndNonBlank() {
        XCTAssertFalse(TranscriptPolicy.shouldRenderTranscript(transcriptAvailable: true, transcript: "  \n"))
        XCTAssertFalse(TranscriptPolicy.shouldRenderTranscript(transcriptAvailable: false, transcript: "有字"))
        XCTAssertTrue(TranscriptPolicy.shouldRenderTranscript(transcriptAvailable: true, transcript: "爸爸看到你啦"))
    }

    private func sampleType(id: String, name: String, isPreset: Bool, isActive: Bool) -> ActivityTypeDTO {
        ActivityTypeDTO(
            id: id,
            code: isPreset ? "rope" : "custom",
            name: name,
            category: isPreset ? "sport" : "custom",
            iconKey: "star",
            metricType: "count",
            unit: "个",
            pbEnabled: true,
            softLimit: 1000,
            hardLimit: 99999,
            isPreset: isPreset,
            isActive: isActive,
            version: 1
        )
    }

    private func sampleRecord(id: String, type: String, date: String, at: String) -> ActivityRecordDTO {
        ActivityRecordDTO(
            id: id,
            activityTypeId: type,
            name: nil,
            value: 10,
            unit: "个",
            completedAt: at,
            businessDate: BusinessDate(iso: date)!,
            source: "extra",
            isBreakthrough: false,
            version: 1
        )
    }
}
