import Domain
import Foundation
import Wire

public enum UITestFixture {
    public static let today = BusinessDate(iso: "2026-12-26")!
    static let pianoId = "01PIANO0000000000000000001"
    static let englishId = "01ENGDDAYY0000000000000001"
    static let readingId = "01READNG000000000000000001"
    static let ropeId = "01ROPE00000000000000000001"
    static let danceId = "01DANCE0000000000000000001"
    static let jugglingId = "01JUGGLING00000000000000001"
    static let drawingId = "01DRAWING00000000000000001"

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
        let familyStore = UserDefaultsFamilyStore()
        familyStore.saveDadAvatarMediaId(nil)
        familyStore.saveLastBusinessDateISO(today.iso)
        UserDefaults.standard.removeObject(forKey: "dc.activityTypeCatalog")
        UserDefaults.standard.removeObject(forKey: "dc.activityRecordsByDate")
        UserDefaults.standard.removeObject(forKey: "dc.shareCardBreakthroughs")
        if scenario == UITestLaunchPolicy.pianoSoftDeleted {
            seedPreviousActiveCatalogIncludingPiano()
        }
        let session = AppSession(
            tokenStore: store,
            familyStore: familyStore,
            transport: UITestTransport(scenario: scenario)
        )
        session.isBound = true
        session.nickname = "小树"
        return session
    }

    /// 模拟重启前本地仍缓存着启用中的「钢琴」，用来覆盖真实后端省略停用项后的复活回归。
    private static func seedPreviousActiveCatalogIncludingPiano() {
        let types = [
            ActivityTypeDTO(id: pianoId, code: "piano", name: "钢琴", category: "interest", iconKey: "piano", metricType: "minutes", unit: "分钟", pbEnabled: true, softLimit: 120, hardLimit: 1440, isPreset: true, isActive: true, version: 1, sortOrder: 10),
            ActivityTypeDTO(id: ropeId, code: "rope", name: "跳绳", category: "sport", iconKey: "rope", metricType: "count", unit: "个", pbEnabled: true, softLimit: 1000, hardLimit: 99999, isPreset: true, isActive: true, version: 1, sortOrder: 20),
            ActivityTypeDTO(id: danceId, code: "dance", name: "舞蹈", category: "interest", iconKey: "dance", metricType: "minutes", unit: "分钟", pbEnabled: true, softLimit: 120, hardLimit: 1440, isPreset: true, isActive: true, version: 1, sortOrder: 30),
            ActivityTypeDTO(id: englishId, code: "english_daily", name: "英语", category: "interest", iconKey: "english_daily", metricType: "minutes", unit: "分钟", pbEnabled: true, softLimit: 120, hardLimit: 1440, isPreset: true, isActive: true, version: 1, sortOrder: 40),
            ActivityTypeDTO(id: readingId, code: "reading", name: "阅读", category: "interest", iconKey: "reading", metricType: "minutes", unit: "分钟", pbEnabled: true, softLimit: 120, hardLimit: 1440, isPreset: true, isActive: true, version: 1, sortOrder: 50),
            ActivityTypeDTO(id: jugglingId, code: "juggling", name: "颠球", category: "sport", iconKey: "soccer", metricType: "count", unit: "个", pbEnabled: true, softLimit: 500, hardLimit: 99999, isPreset: true, isActive: true, version: 1, sortOrder: 60)
        ]
        if let data = try? JSONEncoder().encode(types) {
            UserDefaults.standard.set(data, forKey: "dc.activityTypeCatalog")
        }
    }
}

final class UITestTransport: HTTPTransport, @unchecked Sendable {
    private let scenario: String
    private var weeklyVersion = 3
    private var records: [[String: Any]] = []
    private var reasonId = "reason-ui-1"
    private var reasonVersion = 1
    private var reasonTranscript: String?
    private var reasonTag: String?
    private var reasonActive = false
    private var catalog: [[String: Any]] = []
    private var customSeq = 1
    private var delayHomeRefresh = false
    private let lock = NSLock()

    init(scenario: String) {
        self.scenario = scenario
        catalog = Self.defaultCatalog()
        if scenario == UITestLaunchPolicy.homeV6
            || scenario == UITestLaunchPolicy.homeEdit
            || scenario == UITestLaunchPolicy.homeLatestNote
            || scenario == UITestLaunchPolicy.growthV1
            || scenario == UITestLaunchPolicy.homeComplete
            || scenario == UITestLaunchPolicy.homeDailyPoemLong {
            records = [
                recordDict(id: "r-en", type: UITestFixture.englishId, name: "英语", value: 20, unit: "分钟", at: "2026-12-26T18:10:00+08:00", source: "plan", breakthrough: false),
                recordDict(id: "r-pn", type: UITestFixture.pianoId, name: "钢琴", value: 25, unit: "分钟", at: "2026-12-26T18:20:00+08:00", source: "plan", breakthrough: false),
                recordDict(id: "r-rp", type: UITestFixture.ropeId, name: "跳绳", value: 128, unit: "个", at: "2026-12-26T18:30:00+08:00", source: "plan", breakthrough: true),
                recordDict(id: "r-dn", type: UITestFixture.danceId, name: "舞蹈", value: 20, unit: "分钟", at: "2026-12-26T19:00:00+08:00", source: "extra", breakthrough: false)
            ]
        }
        if scenario == UITestLaunchPolicy.homeEdit {
            records.append(recordDict(id: "r-en-2", type: UITestFixture.englishId, name: "英语", value: 15, unit: "分钟", at: "2026-12-26T19:30:00+08:00", source: "plan", breakthrough: false))
        }
        if scenario == UITestLaunchPolicy.homeComplete {
            records.append(recordDict(id: "r-rd", type: UITestFixture.readingId, name: "阅读", value: 18, unit: "分钟", at: "2026-12-26T18:40:00+08:00", source: "plan", breakthrough: false))
        }
        if scenario == UITestLaunchPolicy.growthV1 || scenario == UITestLaunchPolicy.homeLatestNote {
            records.append(contentsOf: [
                recordDict(id: "r-rp-25-extra", type: UITestFixture.ropeId, name: "跳绳", value: 86, unit: "个", at: "2026-12-25T08:42:00+08:00", source: "extra", breakthrough: false, date: "2026-12-25"),
                recordDict(id: "r-rp-25", type: UITestFixture.ropeId, name: "跳绳", value: 120, unit: "个", at: "2026-12-25T18:52:00+08:00", source: "optional", breakthrough: true, date: "2026-12-25"),
                recordDict(id: "r-jg", type: UITestFixture.jugglingId, name: "颠球", value: 12, unit: "个", at: "2026-12-26T18:10:00+08:00", source: "extra", breakthrough: false),
                recordDict(id: "r-pn-1", type: UITestFixture.pianoId, name: "钢琴", value: 20, unit: "分钟", at: "2026-12-26T18:20:00+08:00", source: "extra", breakthrough: false),
                recordDict(id: "r-pn-2", type: UITestFixture.pianoId, name: "钢琴", value: 20, unit: "分钟", at: "2026-12-26T19:10:00+08:00", source: "extra", breakthrough: false),
                recordDict(id: "r-dn-26", type: UITestFixture.danceId, name: "舞蹈", value: 50, unit: "分钟", at: "2026-12-26T19:20:00+08:00", source: "extra", breakthrough: false),
                recordDict(id: "r-rp-26", type: UITestFixture.ropeId, name: "跳绳", value: 20, unit: "个", at: "2026-12-26T19:30:00+08:00", source: "extra", breakthrough: false)
            ])
        }
        if scenario == UITestLaunchPolicy.homeReason {
            reasonActive = true
            reasonTranscript = "今天下课晚了"
            reasonTag = "late_class"
        }
        if scenario == UITestLaunchPolicy.customActivityPicker {
            catalog.append(
                Self.customCatalogItem(
                    id: UITestFixture.drawingId,
                    name: "画画",
                    metric: "minutes",
                    unit: "分钟",
                    sortOrder: 70
                )
            )
        }
        if scenario == UITestLaunchPolicy.pianoSoftDeleted {
            if let index = catalog.firstIndex(where: { ($0["id"] as? String) == UITestFixture.pianoId }) {
                catalog[index]["isActive"] = false
            }
            records = [
                recordDict(id: "r-en", type: UITestFixture.englishId, name: "英语", value: 18, unit: "分钟", at: "2026-12-26T18:10:00+08:00", source: "plan", breakthrough: false),
                recordDict(id: "r-pn", type: UITestFixture.pianoId, name: "钢琴", value: 20, unit: "分钟", at: "2026-12-26T18:20:00+08:00", source: "plan", breakthrough: false),
                recordDict(id: "r-rp", type: UITestFixture.ropeId, name: "跳绳", value: 128, unit: "个", at: "2026-12-26T18:30:00+08:00", source: "plan", breakthrough: true)
            ]
        }
    }

    func send(_ request: HTTPRequest) async throws -> HTTPResponse {
        if scenario == UITestLaunchPolicy.delayedRecordPop,
           request.method == "POST",
           request.path.contains("/activity-records") {
            try await Task.sleep(nanoseconds: 3_000_000_000)
        }
        if scenario == UITestLaunchPolicy.recordSubmitFastFeedback,
           request.method == "GET",
           request.path.contains("/home") {
            lock.lock()
            let shouldDelay = delayHomeRefresh
            lock.unlock()
            if shouldDelay {
                try await Task.sleep(nanoseconds: 3_000_000_000)
            }
        }
        if scenario == UITestLaunchPolicy.weeklyPlanSaveFailure,
           request.method == "PUT",
           request.path.contains("/weekly-plans/") {
            return json(status: 500, body: #"{"code":"INTERNAL","message":"fail","requestId":"ui"}"#)
        }
        if request.path.contains("/activity-types/"),
           request.method == "PATCH",
           scenario == UITestLaunchPolicy.activityManageConflict {
            return json(
                status: 409,
                body: #"{"code":"STATE_CONFLICT","message":"已有记录的项目不能修改记录方式或单位","data":null,"requestId":"ui"}"#
            )
        }
        return json(status: 200, body: envelope(for: request))
    }

    private func envelope(for request: HTTPRequest) -> String {
        let path = request.path
        if path.contains("/family/bootstrap") {
            return wrap(bootstrapJSON)
        }
        if path.contains("/home") {
            return wrap(homeJSON(for: request))
        }
        if path.contains("/activity-types/") && request.method == "PATCH" {
            return wrap(patchedTypeJSON(path: path, body: request.body))
        }
        if path.contains("/activity-types/") && request.method == "DELETE" {
            return wrap(deletedTypeJSON(path: path, version: request.query["version"]))
        }
        if path.contains("/activity-types") && request.method == "POST" {
            return wrap(createdTypeJSON(body: request.body))
        }
        if path.contains("/activity-types") {
            // 真实后端忽略 includeInactive，只返回启用项。
            return wrap(activityTypesPageJSON())
        }
        if path.contains("/check-ins") && !path.contains("/check-ins/") {
            return wrap(checkInMonthJSON)
        }
        if path.contains("/personal-bests") {
            return wrap(personalBestJSON)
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
            if scenario == UITestLaunchPolicy.recordSubmitFastFeedback {
                lock.lock()
                delayHomeRefresh = true
                lock.unlock()
            }
            return wrap(createdRecordJSON(body: request.body))
        }
        if path.contains("/activity-records/") && request.method == "PATCH" {
            return wrap(patchedRecordJSON(path: path, body: request.body))
        }
        if path.contains("/activity-records/") && request.method == "DELETE" {
            deleteRecord(path: path)
            return wrap("{}")
        }
        if path.contains("/activity-records") {
            return wrap(activityRecordsPageJSON)
        }
        if path.contains("/incomplete-reasons") && request.method == "POST" {
            reasonActive = true
            reasonVersion = 1
            applyReasonBody(request.body)
            return wrap(incompleteReasonResponseJSON)
        }
        if path.contains("/incomplete-reasons/") && request.method == "PATCH" {
            reasonId = "reason-ui-2"
            reasonVersion = 1
            reasonActive = true
            applyReasonBody(request.body)
            return wrap(incompleteReasonResponseJSON)
        }
        if path.contains("/incomplete-reasons/") && request.method == "DELETE" {
            reasonActive = false
            reasonTranscript = nil
            reasonTag = nil
            return wrap("{}")
        }
        if path.contains("/dad-notes/") {
            return wrap(dadNoteEnvelopeJSON(path: path))
        }
        if path.contains("/check-ins/") {
            return wrap(checkInDetailJSON(path: path))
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

    private func homeJSON(for request: HTTPRequest) -> String {
        if let date = request.query["date"], date != "2026-12-26" {
            return historicalHomeJSON(date: date)
        }
        return homeJSON
    }

    private var homeJSON: String {
        if scenario == UITestLaunchPolicy.homeV6
            || scenario == UITestLaunchPolicy.homeEdit
            || scenario == UITestLaunchPolicy.homeLatestNote
            || scenario == UITestLaunchPolicy.growthV1
            || scenario == UITestLaunchPolicy.homeComplete
            || scenario == UITestLaunchPolicy.pianoSoftDeleted
            || scenario == UITestLaunchPolicy.homeDailyPoemLong {
            let englishStatus = records.contains(where: { ($0["activityTypeId"] as? String) == UITestFixture.englishId }) ? "completed" : "pending"
            let readingStatus = records.contains(where: { ($0["activityTypeId"] as? String) == UITestFixture.readingId }) ? "completed" : "pending"
            let completed = [englishStatus, readingStatus, "completed", "completed"].filter { $0 == "completed" }.count
            let latest = latestDadTextNoteJSON
            let checkInStatus = completed == 4 ? "completed" : "partial"
            let quoteText = scenario == UITestLaunchPolicy.homeDailyPoemLong
                ? "六出飞花入户时，坐看青竹变琼枝。如今好上高楼望，盖尽人间恶路岐。"
                : "六出飞花入户时，坐看青竹变琼枝。"
            let quoteAuthor = scenario == UITestLaunchPolicy.homeDailyPoemLong
                ? "唐·高骈《对雪》全诗出处"
                : "唐·高骈《对雪》"
            let funnyTwist = "六瓣雪花飘进窗前，坐在屋里看着翠绿的竹子慢慢变成一片银白，冬天也悄悄变得浪漫起来。"
            return """
            {"businessDate":"2026-12-26","greeting":{"date":"2026-12-26","greetingText":"每一次坚持都值得开心","quoteText":"\(quoteText)","quoteAuthor":"\(quoteAuthor)","funnyTwist":"\(funnyTwist)","source":"FALLBACK_BANK"},"dadNote":{"id":"n-ui","targetDate":"2026-12-25","contentType":"TEXT","content":"不错不错，昨天跳绳和钢琴都很认真，今天也继续加油呀！","hasAudio":true,"audioMediaId":"m-ui","durationSec":6,"transcriptAvailable":false,"transcript":null,"readAt":null,"playedAt":null,"savedAt":"2026-12-25T21:10:00+08:00","version":1},"latestDadTextNote":\(latest),"plan":{"state":"planned","items":[{"planItemId":"p-en","activityTypeId":"\(UITestFixture.englishId)","code":"english_daily","name":"英语","status":"\(englishStatus)","explained":false,"completedLater":false},{"planItemId":"p-rd","activityTypeId":"\(UITestFixture.readingId)","code":"reading","name":"阅读","status":"\(readingStatus)","explained":false,"completedLater":false},{"planItemId":"p-pn","activityTypeId":"\(UITestFixture.pianoId)","code":"piano","name":"钢琴","status":"completed","explained":false,"completedLater":false},{"planItemId":"p-rp","activityTypeId":"\(UITestFixture.ropeId)","code":"rope","name":"跳绳","status":"completed","explained":false,"completedLater":false}],"mandatory":[],"optional":[]},"checkIn":{"status":"\(checkInStatus)","plannedCount":4,"completedCount":\(completed),"checkedInAt":null,"streakDays":5,"version":1},"optionalAssignment":null,"incompleteReasons":[]}
            """
        }
        if scenario == UITestLaunchPolicy.homeNoLatestNote || scenario == UITestLaunchPolicy.growthVoiceOnlyNote {
            return """
            {"businessDate":"2026-12-26","greeting":{"date":"2026-12-26","greetingText":"每一次坚持都值得开心","quoteText":"学而时习之，不亦说乎。","quoteAuthor":"孔子","funnyTwist":"今天学、过两天再练，知识会更愿意留下来。","source":"FALLBACK_BANK"},"dadNote":null,"latestDadTextNote":null,"plan":{"state":"planned","items":[{"planItemId":"p-en","activityTypeId":"\(UITestFixture.englishId)","code":"english_daily","name":"英语","status":"pending","explained":false,"completedLater":false},{"planItemId":"p-rd","activityTypeId":"\(UITestFixture.readingId)","code":"reading","name":"阅读","status":"pending","explained":false,"completedLater":false}],"mandatory":[],"optional":[]},"checkIn":{"status":"pending","plannedCount":2,"completedCount":0,"checkedInAt":null,"streakDays":1,"version":1},"optionalAssignment":null,"incompleteReasons":[]}
            """
        }
        if scenario == UITestLaunchPolicy.homeReason {
            let reasons = reasonActive
                ? #"[{"id":"\#(reasonId)","targetType":"all_remaining","targetItemIds":["p-en","p-rd"],"status":"active","version":\#(reasonVersion),"transcript":"\#(reasonTranscript ?? "")","reasonTag":"\#(reasonTag ?? "")","hasVoice":false,"durationSec":null,"contentDeleted":false}]"#
                : "[]"
            let explained = reasonActive ? "true" : "false"
            return """
            {"businessDate":"2026-12-26","greeting":{"date":"2026-12-26","greetingText":"放学啦","quoteText":"慢慢来","quoteAuthor":"爸爸","funnyTwist":"先喝口水","source":"FALLBACK_BANK"},"dadNote":null,"plan":{"state":"planned","items":[{"planItemId":"p-en","activityTypeId":"\(UITestFixture.englishId)","code":"english_daily","name":"英语","status":"pending","explained":\(explained),"completedLater":false},{"planItemId":"p-rd","activityTypeId":"\(UITestFixture.readingId)","code":"reading","name":"阅读","status":"pending","explained":\(explained),"completedLater":false}],"mandatory":[],"optional":[]},"checkIn":{"status":"\(reasonActive ? "explained" : "pending")","plannedCount":2,"completedCount":0,"checkedInAt":null,"streakDays":1,"version":1},"optionalAssignment":null,"incompleteReasons":\(reasons)}
            """
        }
        if scenario == UITestLaunchPolicy.homeReasonSubmit {
            let reasons = reasonActive
                ? #"[{"id":"\#(reasonId)","targetType":"all_remaining","targetItemIds":["p-rd"],"status":"active","version":\#(reasonVersion),"transcript":"\#(reasonTranscript ?? "")","reasonTag":"\#(reasonTag ?? "")","hasVoice":false,"durationSec":null,"contentDeleted":false}]"#
                : "[]"
            return """
            {"businessDate":"2026-12-26","greeting":{"date":"2026-12-26","greetingText":"每一次坚持都值得开心","quoteText":"学而时习之，不亦说乎。","quoteAuthor":"孔子","funnyTwist":"今天学、过两天再练，知识会更愿意留下来。","source":"FALLBACK_BANK"},"dadNote":null,"plan":{"state":"planned","items":[{"planItemId":"p-bl","activityTypeId":"\(UITestFixture.ropeId)","code":"rope","name":"颠球","status":"completed","explained":false,"completedLater":false},{"planItemId":"p-rd","activityTypeId":"\(UITestFixture.readingId)","code":"reading","name":"阅读","status":"pending","explained":false,"completedLater":false}],"mandatory":[],"optional":[]},"checkIn":{"status":"\(reasonActive ? "explained" : "partial")","plannedCount":2,"completedCount":1,"checkedInAt":null,"streakDays":1,"version":1},"optionalAssignment":null,"incompleteReasons":\(reasons)}
            """
        }
        return """
        {"businessDate":"2026-12-26","greeting":{"date":"2026-12-26","greetingText":"放学啦","quoteText":"慢慢来","quoteAuthor":"爸爸","funnyTwist":"先喝口水","source":"FALLBACK_BANK"},"dadNote":null,"plan":{"state":"planned","items":[{"planItemId":"p-en","activityTypeId":"\(UITestFixture.englishId)","code":"english_daily","name":"英语","status":"pending","explained":false,"completedLater":false},{"planItemId":"p-rd","activityTypeId":"\(UITestFixture.readingId)","code":"reading","name":"阅读","status":"pending","explained":false,"completedLater":false}],"mandatory":[{"planItemId":"p-en","activityTypeId":"\(UITestFixture.englishId)","code":"english_daily","name":"英语","status":"pending","explained":false,"completedLater":false},{"planItemId":"p-rd","activityTypeId":"\(UITestFixture.readingId)","code":"reading","name":"阅读","status":"pending","explained":false,"completedLater":false}],"optional":[]},"checkIn":{"status":"pending","plannedCount":2,"completedCount":0,"checkedInAt":null,"streakDays":1,"version":1},"optionalAssignment":null,"incompleteReasons":[]}
        """
    }

    private var checkInMonthJSON: String {
        """
        {"month":"2026-12","streakDays":1,"monthCompletedDays":1,"days":[{"businessDate":"2026-12-21","status":"rest","plannedCount":0,"completedCount":0},{"businessDate":"2026-12-25","status":"completed","plannedCount":1,"completedCount":1},{"businessDate":"2026-12-26","status":"partial","plannedCount":2,"completedCount":1}]}
        """
    }

    private var activityRecordsPageJSON: String {
        let items = records.map(recordJSON).joined(separator: ",")
        return #"{"items":[\#(items)],"nextCursor":null}"#
    }

    private var incompleteReasonResponseJSON: String {
        """
        {"reason":{"id":"\(reasonId)","targetType":"all_remaining","targetItemIds":\(scenario == UITestLaunchPolicy.homeReasonSubmit ? "[\"p-rd\"]" : "[\"p-en\",\"p-rd\"]"),"status":"active","version":\(reasonVersion)},"checkIn":{"status":"explained","plannedCount":2,"completedCount":\(scenario == UITestLaunchPolicy.homeReasonSubmit ? 1 : 0),"streakDays":1,"version":2},"successMessage":"谢谢你告诉爸爸，今天辛苦啦，先休息一下吧"}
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
                var dayItems: [String] = []
                if isActiveType(UITestFixture.englishId) {
                    dayItems.append(weeklyItemJSON(id: "w-en", activityTypeId: UITestFixture.englishId, order: 1, code: "english_daily", name: catalogName(UITestFixture.englishId).name))
                }
                if isActiveType(UITestFixture.readingId) {
                    dayItems.append(weeklyItemJSON(id: "w-rd", activityTypeId: UITestFixture.readingId, order: 2, code: "reading", name: catalogName(UITestFixture.readingId).name))
                }
                if weekStart == "2026-12-28" {
                    dayItems.append(pianoWeeklyItemJSON(id: "w-pn-next-mon", order: dayItems.count + 1))
                }
                items = dayItems.filter { !$0.isEmpty }.joined(separator: ",")
            } else if index == 2 {
                items = pianoWeeklyItemJSON(id: "w-pn", order: 1)
            } else {
                items = ""
            }
            return #"{"businessDate":"\#(date.iso)","editable":true,"isRestDay":\#(items.isEmpty),"items":[\#(items)],"mandatoryCount":\#(items.isEmpty ? 0 : items.split(separator: ",").count),"poolCount":0,"expectedDrawCount":0}"#
        }.joined(separator: ",")
        let end = dates.last?.iso ?? weekStart
        return #"{"weekStart":"\#(weekStart)","weekEnd":"\#(end)","status":"active","version":\#(version),"editable":true,"days":[\#(days)]}"#
    }

    private func weeklyItemJSON(id: String, activityTypeId: String, order: Int, code: String? = nil, name: String? = nil, status: String = "pending") -> String {
        let resolved = catalogName(activityTypeId)
        return #"{"id":"\#(id)","activityTypeId":"\#(activityTypeId)","code":"\#(code ?? resolved.code)","name":"\#(name ?? resolved.name)","requirementType":"MANDATORY","displayOrder":\#(order),"status":"\#(status)","locked":false}"#
    }

    private func pianoWeeklyItemJSON(id: String, order: Int) -> String {
        if isActiveType(UITestFixture.pianoId) {
            return weeklyItemJSON(id: id, activityTypeId: UITestFixture.pianoId, order: order, code: "piano", name: catalogName(UITestFixture.pianoId).name)
        }
        if catalogHasType(UITestFixture.pianoId) {
            return weeklyItemJSON(
                id: id,
                activityTypeId: UITestFixture.pianoId,
                order: order,
                code: "piano",
                name: catalogName(UITestFixture.pianoId).name,
                status: "removed"
            )
        }
        return ""
    }

    private func catalogName(_ id: String) -> (code: String, name: String) {
        lock.lock()
        let match = catalog.first(where: { ($0["id"] as? String) == id })
        lock.unlock()
        if let match {
            return ((match["code"] as? String) ?? "custom", (match["name"] as? String) ?? "项目")
        }
        switch id {
        case UITestFixture.englishId: return ("english_daily", "英语")
        case UITestFixture.readingId: return ("reading", "阅读")
        case UITestFixture.pianoId: return ("piano", "钢琴")
        case UITestFixture.ropeId: return ("rope", "跳绳")
        case UITestFixture.danceId: return ("dance", "舞蹈")
        case UITestFixture.jugglingId: return ("juggling", "颠球")
        default: return ("custom", "项目")
        }
    }

    private func recordDict(id: String, type: String, name: String, value: Int, unit: String, at: String, source: String, breakthrough: Bool, date: String = "2026-12-26") -> [String: Any] {
        [
            "id": id,
            "activityTypeId": type,
            "name": name,
            "value": value,
            "unit": unit,
            "completedAt": at,
            "businessDate": date,
            "source": source,
            "isBreakthrough": breakthrough,
            "version": 1
        ]
    }

    private func recordJSON(_ item: [String: Any]) -> String {
        let data = try? JSONSerialization.data(withJSONObject: item)
        return String(data: data ?? Data("{}".utf8), encoding: .utf8) ?? "{}"
    }

    private func patchedRecordJSON(path: String, body: Data?) -> String {
        let id = path.split(separator: "/").last.map(String.init) ?? ""
        var value: Int?
        if let body, let json = try? JSONSerialization.jsonObject(with: body) as? [String: Any] {
            value = json["value"] as? Int
        }
        lock.lock()
        if let index = records.firstIndex(where: { ($0["id"] as? String) == id }) {
            if let value { records[index]["value"] = value }
            records[index]["version"] = ((records[index]["version"] as? Int) ?? 1) + 1
            records[index]["isBreakthrough"] = false
            let item = records[index]
            lock.unlock()
            return """
            {"record":\(recordJSON(item)),"personalBest":null,"pbOutcome":"normal","breakthroughEvent":null,"checkIn":{"status":"partial","plannedCount":4,"completedCount":3,"streakDays":5,"version":2},"affectedTasks":null,"celebration":null}
            """
        }
        lock.unlock()
        return activityRecordJSON
    }

    private func deleteRecord(path: String) {
        let id = path.split(separator: "/").last.map(String.init) ?? ""
        lock.lock()
        records.removeAll { ($0["id"] as? String) == id }
        lock.unlock()
    }

    private func applyReasonBody(_ body: Data?) {
        guard let body, let json = try? JSONSerialization.jsonObject(with: body) as? [String: Any] else { return }
        reasonTranscript = json["transcript"] as? String
        reasonTag = json["reasonTag"] as? String
    }

    private func copyPreviewJSON(weekStart: String) -> String {
        let start = BusinessDate(iso: weekStart) ?? BusinessDate(iso: "2026-12-28")!
        let dates = BusinessCalendar.weekDates(starting: start)
        let days = dates.map { date in
            #"{"businessDate":"\#(date.iso)","items":[{"activityTypeId":"\#(UITestFixture.englishId)","requirementType":"MANDATORY"},{"activityTypeId":"\#(UITestFixture.readingId)","requirementType":"OPTIONAL_POOL"}]}"#
        }.joined(separator: ",")
        return #"{"sourceWeekStart":"2026-12-21","skippedInactiveCount":0,"days":[\#(days)]}"#
    }

    private func activityTypesPageJSON() -> String {
        lock.lock()
        let items = catalog.filter { ($0["isActive"] as? Bool) != false }.sorted {
            (($0["sortOrder"] as? Int) ?? 0) < (($1["sortOrder"] as? Int) ?? 0)
        }.map(typeJSON).joined(separator: ",")
        lock.unlock()
        return #"{"items":[\#(items)],"nextCursor":null}"#
    }

    private func typeJSON(_ item: [String: Any]) -> String {
        let data = try? JSONSerialization.data(withJSONObject: item)
        return String(data: data ?? Data("{}".utf8), encoding: .utf8) ?? "{}"
    }

    private func isActiveType(_ id: String) -> Bool {
        lock.lock()
        let active = catalog.first(where: { ($0["id"] as? String) == id }).flatMap { $0["isActive"] as? Bool } ?? true
        lock.unlock()
        return active
    }

    private func catalogHasType(_ id: String) -> Bool {
        lock.lock()
        let exists = catalog.contains(where: { ($0["id"] as? String) == id })
        lock.unlock()
        return exists
    }

    private func patchedTypeJSON(path: String, body: Data?) -> String {
        let id = path.split(separator: "/").last.map(String.init) ?? ""
        let payload = (body.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] }) ?? [:]
        lock.lock()
        if let index = catalog.firstIndex(where: { ($0["id"] as? String) == id }) {
            if let name = payload["name"] as? String { catalog[index]["name"] = name }
            if let iconKey = payload["iconKey"] as? String { catalog[index]["iconKey"] = iconKey }
            if let metric = payload["metricType"] as? String { catalog[index]["metricType"] = metric }
            if payload["unit"] != nil { catalog[index]["unit"] = payload["unit"] as Any }
            if let sortOrder = payload["sortOrder"] as? Int { catalog[index]["sortOrder"] = sortOrder }
            catalog[index]["version"] = ((catalog[index]["version"] as? Int) ?? 1) + 1
            let item = catalog[index]
            lock.unlock()
            return typeJSON(item)
        }
        lock.unlock()
        return "{}"
    }

    private func deletedTypeJSON(path: String, version: String?) -> String {
        let id = path.split(separator: "/").last.map(String.init) ?? ""
        lock.lock()
        if let index = catalog.firstIndex(where: { ($0["id"] as? String) == id }) {
            catalog[index]["isActive"] = false
            catalog[index]["version"] = ((catalog[index]["version"] as? Int) ?? 1) + 1
            let item = catalog[index]
            lock.unlock()
            _ = version
            return typeJSON(item)
        }
        lock.unlock()
        return "{}"
    }

    private func createdTypeJSON(body: Data?) -> String {
        let payload = (body.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] }) ?? [:]
        lock.lock()
        let id = String(format: "01CSTM%020d", customSeq)
        customSeq += 1
        let item: [String: Any] = [
            "id": id,
            "code": "custom",
            "name": payload["name"] as? String ?? "新项目",
            "category": "custom",
            "iconKey": payload["iconKey"] as? String ?? "star",
            "metricType": payload["metricType"] as? String ?? "minutes",
            "unit": payload["unit"] as? String ?? "分钟",
            "pbEnabled": true,
            "softLimit": 120,
            "hardLimit": 1440,
            "isPreset": false,
            "isActive": true,
            "sortOrder": (catalog.map { ($0["sortOrder"] as? Int) ?? 0 }.max() ?? 0) + 10,
            "version": 1
        ]
        catalog.append(item)
        lock.unlock()
        return typeJSON(item)
    }

    private static func defaultCatalog() -> [[String: Any]] {
        [
            catalogItem(id: UITestFixture.pianoId, code: "piano", name: "钢琴", metric: "minutes", unit: "分钟", sortOrder: 10),
            catalogItem(id: UITestFixture.ropeId, code: "rope", name: "跳绳", metric: "count", unit: "个", sortOrder: 20),
            catalogItem(id: UITestFixture.danceId, code: "dance", name: "舞蹈", metric: "minutes", unit: "分钟", sortOrder: 30),
            catalogItem(id: UITestFixture.englishId, code: "english_daily", name: "英语", metric: "minutes", unit: "分钟", sortOrder: 40),
            catalogItem(id: UITestFixture.readingId, code: "reading", name: "阅读", metric: "minutes", unit: "分钟", sortOrder: 50),
            catalogItem(id: UITestFixture.jugglingId, code: "juggling", name: "颠球", metric: "count", unit: "个", sortOrder: 60)
        ]
    }

    private static func customCatalogItem(id: String, name: String, metric: String, unit: String, sortOrder: Int) -> [String: Any] {
        [
            "id": id,
            "code": "custom",
            "name": name,
            "category": "custom",
            "iconKey": "paint",
            "metricType": metric,
            "unit": unit,
            "pbEnabled": true,
            "softLimit": 120,
            "hardLimit": 1440,
            "isPreset": false,
            "isActive": true,
            "sortOrder": sortOrder,
            "version": 1
        ]
    }

    private static func catalogItem(id: String, code: String, name: String, metric: String, unit: String, sortOrder: Int) -> [String: Any] {
        [
            "id": id,
            "code": code,
            "name": name,
            "category": "interest",
            "iconKey": code,
            "metricType": metric,
            "unit": unit,
            "pbEnabled": true,
            "softLimit": 120,
            "hardLimit": 1440,
            "isPreset": true,
            "isActive": true,
            "sortOrder": sortOrder,
            "version": 1
        ]
    }

    private var activityRecordJSON: String {
        """
        {"record":{"id":"r-ui","activityTypeId":"\(UITestFixture.englishId)","name":"英语","value":20,"unit":"分钟","completedAt":"2026-12-26T18:00:00+08:00","businessDate":"2026-12-26","source":"plan","isBreakthrough":false,"version":1},"personalBest":null,"pbOutcome":"normal","breakthroughEvent":null,"checkIn":{"status":"partial","plannedCount":2,"completedCount":1,"checkedInAt":null,"streakDays":1,"version":2},"affectedTasks":null,"celebration":null}
        """
    }

    private func createdRecordJSON(body: Data?) -> String {
        var activityTypeId = UITestFixture.englishId
        var value = 20
        var source = "plan"
        if let body, let json = try? JSONSerialization.jsonObject(with: body) as? [String: Any] {
            activityTypeId = (json["activityTypeId"] as? String) ?? activityTypeId
            value = (json["value"] as? Int) ?? value
            source = (json["source"] as? String) ?? source
        }
        let catalog = catalogName(activityTypeId)
        let id = "r-created-\(records.count + 1)"
        let item = recordDict(
            id: id,
            type: activityTypeId,
            name: catalog.name,
            value: value,
            unit: catalog.code == "rope" || catalog.code == "juggling" ? "个" : "分钟",
            at: "2026-12-26T20:00:00+08:00",
            source: source,
            breakthrough: false
        )
        lock.lock()
        records.append(item)
        lock.unlock()
        return """
        {"record":\(recordJSON(item)),"personalBest":null,"pbOutcome":"normal","breakthroughEvent":null,"checkIn":{"status":"partial","plannedCount":4,"completedCount":3,"checkedInAt":null,"streakDays":5,"version":2},"affectedTasks":null,"celebration":null}
        """
    }

    private var latestDadTextNoteJSON: String {
        if scenario == UITestLaunchPolicy.growthV1 || scenario == UITestLaunchPolicy.homeLatestNote {
            return #"{"id":"n-25","targetDate":"2026-12-25","contentType":"TEXT","content":"那天跳绳从 86 个练到 120 个，真坚持！","hasAudio":false,"audioMediaId":null,"durationSec":null,"transcriptAvailable":false,"transcript":null,"readAt":null,"playedAt":null,"savedAt":"2026-12-25T21:10:00+08:00","version":1}"#
        }
        return #"{"id":"n-ui","targetDate":"2026-12-25","contentType":"TEXT","content":"不错不错，昨天跳绳和钢琴都很认真，今天也继续加油呀！","hasAudio":true,"audioMediaId":"m-ui","durationSec":6,"transcriptAvailable":false,"transcript":null,"readAt":null,"playedAt":null,"savedAt":"2026-12-25T21:10:00+08:00","version":1}"#
    }

    private func historicalHomeJSON(date: String) -> String {
        """
        {"businessDate":"\(date)","greeting":{"date":"\(date)","greetingText":"每一次坚持都值得开心","quoteText":"慢慢来","quoteAuthor":"爸爸","funnyTwist":"先喝口水","source":"FALLBACK_BANK"},"dadNote":null,"latestDadTextNote":null,"plan":{"state":"planned","items":[],"mandatory":[],"optional":[]},"checkIn":{"status":"completed","plannedCount":2,"completedCount":2,"checkedInAt":null,"streakDays":5,"version":1},"optionalAssignment":null,"incompleteReasons":[]}
        """
    }

    private var personalBestJSON: String {
        if scenario == UITestLaunchPolicy.growthV1 || scenario == UITestLaunchPolicy.homeLatestNote {
            return """
            {"items":[
              {"activityTypeId":"\(UITestFixture.ropeId)","name":"跳绳","unit":"个","bestValue":120,"achievedAt":"2026-12-25T18:52:00+08:00","recordId":"pb-rp","recentEvents":[]},
              {"activityTypeId":"\(UITestFixture.jugglingId)","name":"颠球","unit":"个","bestValue":12,"achievedAt":"2026-12-26T18:10:00+08:00","recordId":"pb-jg","recentEvents":[]},
              {"activityTypeId":"\(UITestFixture.pianoId)","name":"钢琴","unit":"分钟","bestValue":20,"achievedAt":"2026-12-26T18:20:00+08:00","recordId":"pb-pn","recentEvents":[]},
              {"activityTypeId":"\(UITestFixture.danceId)","name":"舞蹈","unit":"分钟","bestValue":50,"achievedAt":"2026-12-26T19:00:00+08:00","recordId":"pb-dn","recentEvents":[]}
            ],"nextCursor":null}
            """
        }
        if scenario == UITestLaunchPolicy.pianoSoftDeleted {
            return """
            {"items":[
              {"activityTypeId":"\(UITestFixture.pianoId)","name":"钢琴","unit":"分钟","bestValue":20,"achievedAt":"2026-12-26T18:20:00+08:00","recordId":"pb-pn","recentEvents":[]},
              {"activityTypeId":"\(UITestFixture.ropeId)","name":"跳绳","unit":"个","bestValue":128,"achievedAt":"2026-12-26T18:30:00+08:00","recordId":"pb-rp","recentEvents":[]}
            ],"nextCursor":null}
            """
        }
        return #"{"items":[],"nextCursor":null}"#
    }

    private func dadNoteEnvelopeJSON(path: String) -> String {
        let date = path.split(separator: "/").last.map(String.init) ?? ""
        if date == "2026-12-25" {
            return #"{"note":\#(latestDadTextNoteJSON),"serverBusinessDate":"2026-12-26"}"#
        }
        if date == "2026-12-26", scenario == UITestLaunchPolicy.growthV1 {
            return #"{"note":{"id":"n-26","targetDate":"2026-12-26","contentType":"TEXT","content":"不错不错，继续加油","hasAudio":false,"savedAt":"2026-12-26T22:40:00+08:00","version":1},"serverBusinessDate":"2026-12-26"}"#
        }
        if date == "2026-12-26", scenario == UITestLaunchPolicy.growthVoiceOnlyNote {
            return #"{"note":{"id":"n-voice","targetDate":"2026-12-26","contentType":"VOICE","content":null,"hasAudio":true,"audioMediaId":"m-voice","durationSec":6,"version":1},"serverBusinessDate":"2026-12-26"}"#
        }
        return #"{"note":null,"serverBusinessDate":"2026-12-26"}"#
    }

    private func checkInDetailJSON(path: String) -> String {
        let date = path.split(separator: "/").last.map(String.init) ?? "2026-12-26"
        if scenario == UITestLaunchPolicy.growthV1 || scenario == UITestLaunchPolicy.homeLatestNote {
            if date == "2026-12-25" {
                return """
                {"businessDate":"2026-12-25","checkIn":{"status":"completed","plannedCount":1,"completedCount":1,"streakDays":5},"items":[{"planItemId":"p-rp-25","activityTypeId":"\(UITestFixture.ropeId)","code":"rope","name":"跳绳","status":"completed","explained":false,"completedLater":false}],"mandatory":[{"planItemId":"p-rp-25","activityTypeId":"\(UITestFixture.ropeId)","code":"rope","name":"跳绳","status":"completed","explained":false,"completedLater":false}],"optional":[],"activities":[{"id":"r-rp-25-extra","activity_type_id":"\(UITestFixture.ropeId)","value":86,"unit":"个","completed_at":"2026-12-25T08:42:00+08:00","is_breakthrough":false,"version":1},{"id":"r-rp-25","activity_type_id":"\(UITestFixture.ropeId)","value":120,"unit":"个","completed_at":"2026-12-25T18:52:00+08:00","is_breakthrough":true,"version":1}],"dadNote":{"id":"n-25","targetDate":"2026-12-25","contentType":"TEXT","content":"那天跳绳从 86 个练到 120 个，真坚持！","hasAudio":false,"savedAt":"2026-12-25T21:10:00+08:00","version":1}}
                """
            }
            if date == "2026-12-26" {
                return """
                {"businessDate":"2026-12-26","checkIn":{"status":"partial","plannedCount":2,"completedCount":1,"streakDays":1},"items":[{"planItemId":"p-jg","activityTypeId":"\(UITestFixture.jugglingId)","code":"juggling","name":"颠球","status":"completed","explained":false,"completedLater":false},{"planItemId":"p-rd","activityTypeId":"\(UITestFixture.readingId)","code":"reading","name":"阅读","status":"pending","explained":false,"completedLater":false}],"mandatory":[{"planItemId":"p-jg","activityTypeId":"\(UITestFixture.jugglingId)","code":"juggling","name":"颠球","status":"completed","explained":false,"completedLater":false},{"planItemId":"p-rd","activityTypeId":"\(UITestFixture.readingId)","code":"reading","name":"阅读","status":"pending","explained":false,"completedLater":false}],"optional":[],"activities":[{"id":"r-jg","activity_type_id":"\(UITestFixture.jugglingId)","value":12,"unit":"个","completed_at":"2026-12-26T18:10:00+08:00","is_breakthrough":false,"version":1},{"id":"r-pn-1","activity_type_id":"\(UITestFixture.pianoId)","value":20,"unit":"分钟","completed_at":"2026-12-26T18:20:00+08:00","is_breakthrough":false,"version":1},{"id":"r-pn-2","activity_type_id":"\(UITestFixture.pianoId)","value":20,"unit":"分钟","completed_at":"2026-12-26T19:10:00+08:00","is_breakthrough":false,"version":1},{"id":"r-dn-26","activity_type_id":"\(UITestFixture.danceId)","value":50,"unit":"分钟","completed_at":"2026-12-26T19:20:00+08:00","is_breakthrough":false,"version":1},{"id":"r-rp-26","activity_type_id":"\(UITestFixture.ropeId)","value":20,"unit":"个","completed_at":"2026-12-26T19:30:00+08:00","is_breakthrough":false,"version":1}],"dadNote":{"id":"n-26","targetDate":"2026-12-26","contentType":"TEXT","content":"不错不错，继续加油","hasAudio":false,"savedAt":"2026-12-26T22:40:00+08:00","version":1}}
                """
            }
        }
        if scenario == UITestLaunchPolicy.growthVoiceOnlyNote, date == "2026-12-26" {
            return """
            {"businessDate":"2026-12-26","checkIn":{"status":"pending","plannedCount":2,"completedCount":0},"items":[{"planItemId":"p-en","activityTypeId":"\(UITestFixture.englishId)","code":"english_daily","name":"英语","status":"pending"},{"planItemId":"p-rd","activityTypeId":"\(UITestFixture.readingId)","code":"reading","name":"阅读","status":"pending"}],"mandatory":[],"optional":[],"activities":[],"dadNote":{"id":"n-voice","targetDate":"2026-12-26","contentType":"VOICE","content":null,"hasAudio":true,"audioMediaId":"m-voice","durationSec":6,"version":1}}
            """
        }
        return """
        {"businessDate":"\(date)","checkIn":{"status":"pending","plannedCount":2,"completedCount":0},"items":[{"planItemId":"p-en","name":"英语","status":"pending"},{"planItemId":"p-rd","name":"阅读","status":"pending"}],"mandatory":[],"optional":[],"activities":[]}
        """
    }

    private var checkInDetailJSON: String {
        checkInDetailJSON(path: "/check-ins/2026-12-26")
    }
}
