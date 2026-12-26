import Domain
import Foundation
import Wire

public enum UITestFixture {
    public static let today = BusinessDate(iso: "2026-12-26")!
    static let pianoId = "01PIANO0000000000000000001"
    static let englishId = "01ENGDDAYY0000000000000001"
    static let readingId = "01READNG000000000000000001"
    static let ropeId = "01ROPE00000000000000000001"

    @MainActor
    public static func makeSession(scenario: String) -> AppSession {
        let store = InMemoryTokenStore()
        try? store.save(
            DeviceBinding(
                deviceToken: "ui-test-token",
                deviceBindingId: "bind-ui",
                familyId: "family-ui",
                childId: "child-ui",
                deviceId: "device-ui"
            )
        )
        let session = AppSession(
            tokenStore: store,
            transport: UITestTransport(scenario: scenario)
        )
        session.isBound = true
        session.nickname = "小树"
        return session
    }
}

final class UITestTransport: HTTPTransport, @unchecked Sendable {
    private let scenario: String
    private var weeklyVersion = 3
    private let lock = NSLock()

    init(scenario: String) {
        self.scenario = scenario
    }

    func send(_ request: HTTPRequest) async throws -> HTTPResponse {
        if scenario == UITestLaunchPolicy.delayedRecordPop,
           request.method == "POST",
           request.path.contains("/activity-records") {
            try await Task.sleep(nanoseconds: 3_000_000_000)
        }
        if scenario == UITestLaunchPolicy.weeklyPlanSaveFailure,
           request.method == "PUT",
           request.path.contains("/weekly-plans/") {
            return json(status: 500, body: #"{"code":"INTERNAL","message":"fail","requestId":"ui"}"#)
        }
        return json(status: 200, body: envelope(for: request))
    }

    private func envelope(for request: HTTPRequest) -> String {
        let path = request.path
        if path.contains("/family/bootstrap") {
            return wrap(bootstrapJSON)
        }
        if path.contains("/home") {
            return wrap(homeJSON)
        }
        if path.contains("/activity-types") {
            return wrap(#"{"items":[\#(typeJSON(id: UITestFixture.pianoId, code: "piano", name: "钢琴", metric: "minutes", unit: "分钟")),\#(typeJSON(id: UITestFixture.englishId, code: "english_daily", name: "英语", metric: "minutes", unit: "分钟")),\#(typeJSON(id: UITestFixture.readingId, code: "reading", name: "阅读", metric: "minutes", unit: "分钟")),\#(typeJSON(id: UITestFixture.ropeId, code: "rope", name: "跳绳", metric: "count", unit: "个"))],"nextCursor":null}"#)
        }
        if path.contains("/weekly-plans/") && path.contains("/copy-preview") {
            return wrap(copyPreviewJSON(weekStart: weekStart(from: path)))
        }
        if path.contains("/weekly-plans/") {
            if request.method == "PUT" {
                lock.lock()
                weeklyVersion += 1
                let version = weeklyVersion
                lock.unlock()
                return wrap(weeklyPlanJSON(weekStart: weekStart(from: path), version: version, requestBody: request.body))
            }
            return wrap(weeklyPlanJSON(weekStart: weekStart(from: path), version: weeklyVersion, requestBody: nil))
        }
        if path.contains("/activity-records") && request.method == "POST" {
            return wrap(activityRecordJSON)
        }
        if path.contains("/activity-records") {
            return wrap(#"{"items":[],"nextCursor":null}"#)
        }
        if path.contains("/check-ins/") {
            return wrap(checkInDetailJSON)
        }
        return wrap("{}")
    }

    private func weekStart(from path: String) -> String {
        let parts = path.split(separator: "/")
        if let index = parts.firstIndex(of: "weekly-plans"), parts.count > index + 1 {
            return String(parts[index + 1])
        }
        return "2026-12-28"
    }

    private func wrap(_ data: String) -> String {
        #"{"code":"OK","message":"ok","requestId":"ui","data":\#(data)}"#
    }

    private func json(status: Int, body: String) -> HTTPResponse {
        HTTPResponse(statusCode: status, body: Data(body.utf8))
    }

    private var bootstrapJSON: String {
        """
        {"serverBusinessDate":"2026-12-26","family":{"name":"测试家庭","timezone":"Asia/Shanghai","privacyConfirmedAt":null,"settingsVersion":1},"child":{"id":"child-ui","nickname":"小树","grade":3,"englishAccent":"en-US","mathScope":"grade3"},"dadAvatar":null,"dadPhotos":[],"encouragementClipsByScene":{},"activityTypesVersion":1,"assetsVersion":1,"features":{"whisperDeployed":false,"dadNoteTranscriptionAvailable":false}}
        """
    }

    private var homeJSON: String {
        """
        {"businessDate":"2026-12-26","greeting":{"date":"2026-12-26","greetingText":"放学啦","quoteText":"慢慢来","quoteAuthor":"爸爸","funnyTwist":"先喝口水","source":"FALLBACK_BANK"},"dadNote":null,"plan":{"state":"planned","items":[{"planItemId":"p-en","activityTypeId":"\(UITestFixture.englishId)","code":"english_daily","name":"英语","status":"pending","explained":false,"completedLater":false},{"planItemId":"p-rd","activityTypeId":"\(UITestFixture.readingId)","code":"reading","name":"阅读","status":"pending","explained":false,"completedLater":false}],"mandatory":[{"planItemId":"p-en","activityTypeId":"\(UITestFixture.englishId)","code":"english_daily","name":"英语","status":"pending","explained":false,"completedLater":false},{"planItemId":"p-rd","activityTypeId":"\(UITestFixture.readingId)","code":"reading","name":"阅读","status":"pending","explained":false,"completedLater":false}],"optional":[]},"checkIn":{"status":"pending","plannedCount":2,"completedCount":0,"checkedInAt":null,"streakDays":1,"version":1},"optionalAssignment":null,"incompleteReasons":[]}
        """
    }

    private func weeklyPlanJSON(weekStart: String, version: Int, requestBody: Data?) -> String {
        let start = BusinessDate(iso: weekStart) ?? BusinessDate(iso: "2026-12-28")!
        let dates = BusinessCalendar.weekDates(starting: start)
        let days = dates.enumerated().map { index, date in
            let items: String
            if let requestBody,
               let payload = try? JSONDecoder().decode(PutWeeklyPlanRequest.self, from: requestBody),
               let day = payload.days.first(where: { $0.businessDate == date }) {
                items = day.items.enumerated().map { order, item in
                    weeklyItemJSON(id: "saved-\(date.iso)-\(order)", activityTypeId: item.activityTypeId, order: order + 1)
                }.joined(separator: ",")
            } else if index == 0 {
                items = [
                    weeklyItemJSON(id: "w-en", activityTypeId: UITestFixture.englishId, order: 1, code: "english_daily", name: "英语"),
                    weeklyItemJSON(id: "w-rd", activityTypeId: UITestFixture.readingId, order: 2, code: "reading", name: "阅读")
                ].joined(separator: ",")
            } else if index == 2 {
                items = weeklyItemJSON(id: "w-pn", activityTypeId: UITestFixture.pianoId, order: 1, code: "piano", name: "钢琴")
            } else {
                items = ""
            }
            return #"{"businessDate":"\#(date.iso)","editable":true,"isRestDay":\#(items.isEmpty),"items":[\#(items)],"mandatoryCount":\#(items.isEmpty ? 0 : items.split(separator: ",").count),"poolCount":0,"expectedDrawCount":0}"#
        }.joined(separator: ",")
        let end = dates.last?.iso ?? weekStart
        return #"{"weekStart":"\#(weekStart)","weekEnd":"\#(end)","status":"active","version":\#(version),"editable":true,"days":[\#(days)]}"#
    }

    private func weeklyItemJSON(id: String, activityTypeId: String, order: Int, code: String? = nil, name: String? = nil) -> String {
        let resolved = catalogName(activityTypeId)
        return #"{"id":"\#(id)","activityTypeId":"\#(activityTypeId)","code":"\#(code ?? resolved.code)","name":"\#(name ?? resolved.name)","requirementType":"MANDATORY","displayOrder":\#(order),"status":"pending","locked":false}"#
    }

    private func catalogName(_ id: String) -> (code: String, name: String) {
        switch id {
        case UITestFixture.englishId: return ("english_daily", "英语")
        case UITestFixture.readingId: return ("reading", "阅读")
        case UITestFixture.pianoId: return ("piano", "钢琴")
        case UITestFixture.ropeId: return ("rope", "跳绳")
        default: return ("custom", "项目")
        }
    }

    private func copyPreviewJSON(weekStart: String) -> String {
        let start = BusinessDate(iso: weekStart) ?? BusinessDate(iso: "2026-12-28")!
        let dates = BusinessCalendar.weekDates(starting: start)
        let days = dates.map { date in
            #"{"businessDate":"\#(date.iso)","items":[{"activityTypeId":"\#(UITestFixture.englishId)","requirementType":"MANDATORY"},{"activityTypeId":"\#(UITestFixture.readingId)","requirementType":"OPTIONAL_POOL"}]}"#
        }.joined(separator: ",")
        return #"{"sourceWeekStart":"2026-12-21","skippedInactiveCount":0,"days":[\#(days)]}"#
    }

    private func typeJSON(id: String, code: String, name: String, metric: String, unit: String) -> String {
        #"{"id":"\#(id)","code":"\#(code)","name":"\#(name)","category":"interest","iconKey":"\#(code)","metricType":"\#(metric)","unit":"\#(unit)","pbEnabled":true,"softLimit":120,"hardLimit":1440,"isPreset":true,"isActive":true,"version":1}"#
    }

    private var activityRecordJSON: String {
        """
        {"record":{"id":"r-ui","activityTypeId":"\(UITestFixture.englishId)","name":"英语","value":20,"unit":"分钟","completedAt":"2026-12-26T18:00:00+08:00","businessDate":"2026-12-26","source":"plan","isBreakthrough":false,"version":1},"personalBest":null,"pbOutcome":"normal","breakthroughEvent":null,"checkIn":{"status":"partial","plannedCount":2,"completedCount":1,"checkedInAt":null,"streakDays":1,"version":2},"affectedTasks":null,"celebration":null}
        """
    }

    private var checkInDetailJSON: String {
        """
        {"businessDate":"2026-12-26","checkIn":{"status":"pending","plannedCount":2,"completedCount":0},"items":[{"planItemId":"p-en","name":"英语","status":"pending"},{"planItemId":"p-rd","name":"阅读","status":"pending"}],"mandatory":[],"optional":[],"activities":[]}
        """
    }
}
