import Algorithms
import Domain
import Wire
import XCTest
@testable import AppleClient

final class GrowthRecordPerformanceSessionTests: XCTestCase {
    @MainActor
    func testEnrichedDayDetailSkipsActivityRecordsDadNotesAndHome() async throws {
        let transport = GrowthRecordingTransport(detailStyle: .enriched)
        let session = makeSession(transport: transport)
        seedCatalog(session)

        let detail = try await session.loadCheckInDetail(date: BusinessDate(iso: "2026-12-26")!)

        XCTAssertEqual(detail.activities.first?.source, "plan")
        XCTAssertEqual(detail.activities.first?.planItemId, "p-rd")
        XCTAssertEqual(detail.incompleteReasons, [])
        XCTAssertEqual(transport.count(containing: "/check-ins/2026-12-26"), 1)
        XCTAssertEqual(transport.count(containing: "/activity-records"), 0)
        XCTAssertEqual(transport.count(containing: "/dad-notes/"), 0)
        XCTAssertEqual(transport.count(containing: "/home"), 0)
        XCTAssertEqual(session.cachedCheckInDetails["2026-12-26"]?.businessDate.iso, "2026-12-26")
    }

    @MainActor
    func testLegacyDayDetailBackfillsRecordsButSkipsDadNotesAndHome() async throws {
        let transport = GrowthRecordingTransport(detailStyle: .legacy)
        let session = makeSession(transport: transport)
        seedCatalog(session)

        let detail = try await session.loadCheckInDetail(date: BusinessDate(iso: "2026-12-26")!)

        XCTAssertEqual(detail.activities.first?.source, "extra")
        XCTAssertNil(detail.incompleteReasons)
        XCTAssertGreaterThanOrEqual(transport.count(containing: "/activity-records"), 1)
        XCTAssertEqual(transport.count(containing: "/dad-notes/"), 0)
        XCTAssertEqual(transport.count(containing: "/home"), 0)
    }

    @MainActor
    func testPresentEmptyIncompleteReasonsDoesNotFetchHome() async throws {
        let transport = GrowthRecordingTransport(detailStyle: .emptyReasons)
        let session = makeSession(transport: transport)
        seedCatalog(session)

        let detail = try await session.loadCheckInDetail(date: BusinessDate(iso: "2026-12-26")!)

        XCTAssertEqual(detail.incompleteReasons, [])
        XCTAssertEqual(transport.count(containing: "/home"), 0)
        XCTAssertEqual(transport.count(containing: "/dad-notes/"), 0)
    }

    @MainActor
    func testEnsureActivityTypesUsesMemoryCatalogWithoutAwaitingNetwork() async throws {
        let transport = GrowthRecordingTransport(detailStyle: .enriched, delayNanoseconds: 250_000_000)
        let session = makeSession(transport: transport)
        seedCatalog(session)

        let started = Date()
        await session.ensureActivityTypesAvailable()
        let elapsed = Date().timeIntervalSince(started)

        XCTAssertLessThan(elapsed, 0.2)
        XCTAssertEqual(transport.count(containing: "/activity-types"), 0)
    }

    @MainActor
    func testMonthAndDayCachesHitAndMutationInvalidatesTargetDate() async throws {
        let transport = GrowthRecordingTransport(detailStyle: .enriched)
        let session = makeSession(transport: transport)
        seedCatalog(session)
        let month = YearMonth(year: 2026, month: 12)
        let date = BusinessDate(iso: "2026-12-26")!

        _ = try await session.loadCheckInMonth(month)
        _ = try await session.loadCheckInDetail(date: date)
        XCTAssertNotNil(session.cachedCheckInMonths["2026-12"])
        XCTAssertNotNil(session.cachedCheckInDetails["2026-12-26"])

        session.invalidateGrowthDayCaches(for: date)
        XCTAssertNil(session.cachedCheckInMonths["2026-12"])
        XCTAssertNil(session.cachedCheckInDetails["2026-12-26"])

        _ = try await session.loadCheckInDetail(date: date)
        XCTAssertNotNil(session.cachedCheckInDetails["2026-12-26"])
        XCTAssertEqual(transport.count(containing: "/check-ins/2026-12-26"), 2)
    }

    @MainActor
    func testStaleDayDetailDoesNotOverwriteCacheAfterInvalidation() async throws {
        let transport = GrowthRecordingTransport(detailStyle: .enriched, delayNanoseconds: 180_000_000)
        let session = makeSession(transport: transport)
        seedCatalog(session)
        let date = BusinessDate(iso: "2026-12-26")!

        async let pending = session.loadCheckInDetail(date: date)
        try await Task.sleep(nanoseconds: 40_000_000)
        session.invalidateGrowthDayCaches(for: date)
        _ = try await pending

        XCTAssertNil(session.cachedCheckInDetails["2026-12-26"])
    }

    @MainActor
    func testPrefetchAdjacentDaysIsDeduplicated() async throws {
        let transport = GrowthRecordingTransport(detailStyle: .enriched, delayNanoseconds: 80_000_000)
        let session = makeSession(transport: transport)
        seedCatalog(session)
        let date = BusinessDate(iso: "2026-12-26")!

        session.prefetchAdjacentCheckInDetails(around: date)
        session.prefetchAdjacentCheckInDetails(around: date)
        try await Task.sleep(nanoseconds: 250_000_000)

        XCTAssertEqual(transport.count(containing: "/check-ins/2026-12-25"), 1)
        XCTAssertEqual(transport.count(containing: "/check-ins/2026-12-27"), 1)
        XCTAssertNotNil(session.cachedCheckInDetails["2026-12-25"])
        XCTAssertNotNil(session.cachedCheckInDetails["2026-12-27"])
    }

    @MainActor
    func testPersonalBestsCacheHitAndBackgroundSafeReload() async throws {
        let transport = GrowthRecordingTransport(detailStyle: .enriched)
        let session = makeSession(transport: transport)
        seedCatalog(session)

        let first = try await session.loadPersonalBests()
        XCTAssertEqual(first.first?.bestValue, 120)
        XCTAssertEqual(session.cachedPersonalBests?.first?.bestValue, 120)
        XCTAssertEqual(transport.count(containing: "/personal-bests"), 1)

        await session.prefetchPersonalBests()
        try await Task.sleep(nanoseconds: 80_000_000)
        XCTAssertEqual(session.cachedPersonalBests?.first?.activityTypeId, "rope-1")
        XCTAssertGreaterThanOrEqual(transport.count(containing: "/personal-bests"), 2)
    }

    @MainActor
    func testLoadRecordMetricsSkipsPersonalBestEventsAndFetchesInParallel() async throws {
        let transport = GrowthRecordingTransport(detailStyle: .enriched, delayNanoseconds: 120_000_000)
        let session = makeSession(transport: transport)
        seedCatalog(session)

        let started = Date()
        let snapshot = try await session.loadRecordMetrics(activityTypeId: "rope-1")
        let elapsed = Date().timeIntervalSince(started)

        XCTAssertEqual(snapshot.lastCaption, "20 个 · 12-26")
        XCTAssertEqual(snapshot.bestCaption, "120 个")
        XCTAssertEqual(transport.count(containing: "/personal-bests/rope-1/events"), 0)
        XCTAssertEqual(transport.count(containing: "/activity-records"), 1)
        XCTAssertEqual(transport.count(containing: "/personal-bests"), 1)
        XCTAssertLessThan(elapsed, 0.22, "records and personal bests should overlap")
        XCTAssertEqual(session.cachedRecordMetrics["rope-1"]?.lastCaption, snapshot.lastCaption)
    }

    @MainActor
    func testNewRecordPageSkipsTodayActivityRecordsRefresh() async throws {
        let transport = GrowthRecordingTransport(detailStyle: .enriched)
        let session = makeSession(transport: transport)
        seedCatalog(session)

        await session.prepareRecordActivityLoad(isEditing: false, editingRecordId: nil)

        XCTAssertEqual(transport.count(containing: "/activity-records"), 0)
        XCTAssertEqual(transport.count(containing: "/activity-types"), 0)
    }

    @MainActor
    func testEditingMissingLocalRecordRefreshesTodayRecords() async throws {
        let transport = GrowthRecordingTransport(detailStyle: .enriched)
        let session = makeSession(transport: transport)
        seedCatalog(session)

        await session.prepareRecordActivityLoad(isEditing: true, editingRecordId: "missing-record")

        XCTAssertGreaterThanOrEqual(transport.count(containing: "/activity-records"), 1)
    }

    @MainActor
    func testSaveResponseUpdatesRecordMetricsCacheWithoutReloading() async throws {
        let transport = GrowthRecordingTransport(detailStyle: .enriched)
        let session = makeSession(transport: transport)
        seedCatalog(session)
        let response = try decodeRecordResponse()

        await session.applySuccessfulRecord(response, metricType: "count")

        XCTAssertEqual(session.cachedRecordMetrics["rope-1"]?.lastCaption.contains("80"), true)
        XCTAssertEqual(session.cachedPersonalBests?.first?.bestValue, 80)
        XCTAssertNil(session.cachedCheckInDetails["2026-12-26"])
    }

    @MainActor
    private func makeSession(transport: GrowthRecordingTransport) -> AppSession {
        let store = InMemoryTokenStore()
        try? store.save(
            DeviceBinding(
                deviceToken: "token",
                deviceBindingId: "bind",
                familyId: "family",
                childId: "child",
                deviceId: "device"
            )
        )
        return AppSession(
            tokenStore: store,
            familyStore: MemoryFamilyStore(businessDateISO: "2026-12-26"),
            transport: transport,
            files: MediaFileStore(root: temporaryDirectory())
        )
    }

    @MainActor
    private func seedCatalog(_ session: AppSession) {
        let rope = ActivityTypeDTO(
            id: "rope-1",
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
        session.activityTypes = [rope]
        session.activityTypeCatalog = [rope]
    }

    private func temporaryDirectory() -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("dc-growth-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    private func decodeRecordResponse() throws -> ActivityRecordResponse {
        let json = """
        {"record":{"id":"r-new","activityTypeId":"rope-1","name":"跳绳","value":80,"unit":"个","completedAt":"2026-12-26T19:00:00+08:00","businessDate":"2026-12-26","source":"extra","isBreakthrough":true,"version":1,"metricType":"count"},"personalBest":{"bestValue":80,"unit":"个","achievedAt":"2026-12-26T19:00:00+08:00","recordId":"r-new"},"pbOutcome":"breakthrough","breakthroughEvent":{"id":"evt-2","previousValue":120,"newValue":80,"delta":0,"unit":"个"},"checkIn":{"status":"partial","plannedCount":1,"completedCount":1,"checkedInAt":null,"streakDays":2,"version":2},"affectedTasks":[],"celebration":null}
        """
        return try JSONDecoder().decode(ActivityRecordResponse.self, from: Data(json.utf8))
    }
}

enum GrowthDetailStyle {
    case enriched
    case legacy
    case emptyReasons
}

final class GrowthRecordingTransport: HTTPTransport, @unchecked Sendable {
    private let lock = NSLock()
    private var paths: [String] = []
    private let detailStyle: GrowthDetailStyle
    private let delayNanoseconds: UInt64

    init(detailStyle: GrowthDetailStyle, delayNanoseconds: UInt64 = 0) {
        self.detailStyle = detailStyle
        self.delayNanoseconds = delayNanoseconds
    }

    func send(_ request: HTTPRequest) async throws -> HTTPResponse {
        record(request)
        if delayNanoseconds > 0 {
            try await Task.sleep(nanoseconds: delayNanoseconds)
        }
        return HTTPResponse(statusCode: 200, body: Data(envelope(for: request).utf8))
    }

    func count(containing fragment: String) -> Int {
        withLock { paths.filter { $0.contains(fragment) }.count }
    }

    private func record(_ request: HTTPRequest) {
        withLock {
            paths.append("\(request.method) \(request.path)")
        }
    }

    private func withLock<T>(_ body: () -> T) -> T {
        lock.lock()
        defer { lock.unlock() }
        return body()
    }

    private func envelope(for request: HTTPRequest) -> String {
        let data: String
        if request.path.contains("/check-ins/") {
            data = detailJSON(path: request.path)
        } else if request.path.contains("/check-ins") {
            data = #"{"month":"2026-12","streakDays":2,"monthCompletedDays":3,"days":[{"businessDate":"2026-12-26","status":"partial","plannedCount":1,"completedCount":1}]}"#
        } else if request.path.contains("/activity-records") {
            data = #"{"items":[{"id":"r-legacy","activityTypeId":"rope-1","name":"跳绳","value":20,"unit":"个","metricType":"count","completedAt":"2026-12-26T18:00:00+08:00","businessDate":"2026-12-26","source":"extra","isBreakthrough":false,"version":1}],"nextCursor":null}"#
        } else if request.path.contains("/personal-bests/") {
            data = #"{"items":[{"previousValue":10,"newValue":20,"delta":10,"unit":"个"}]}"#
        } else if request.path.contains("/personal-bests") {
            data = #"{"items":[{"activityTypeId":"rope-1","name":"跳绳","unit":"个","metricType":"count","bestValue":120,"achievedAt":"2026-12-25T18:52:00+08:00","recordId":"r-best"}],"nextCursor":null}"#
        } else if request.path.contains("/activity-types") {
            data = #"{"items":[{"id":"rope-1","code":"rope","name":"跳绳","category":"sport","iconKey":"rope","metricType":"count","unit":"个","pbEnabled":true,"softLimit":1000,"hardLimit":99999,"isPreset":true,"isActive":true,"version":1,"sortOrder":20}],"nextCursor":null}"#
        } else if request.path.contains("/dad-notes/") {
            data = #"{"note":null,"serverBusinessDate":"2026-12-26"}"#
        } else if request.path.contains("/home") {
            data = #"{"businessDate":"2026-12-26","greeting":{"date":"2026-12-26","greetingText":"放学啦","quoteText":"慢慢来","quoteAuthor":"爸爸","funnyTwist":"先喝口水","source":"FALLBACK_BANK"},"dadNote":null,"plan":{"state":"planned","items":[],"mandatory":[],"optional":[]},"checkIn":{"status":"pending","plannedCount":1,"completedCount":0},"incompleteReasons":[]}"#
        } else {
            data = "{}"
        }
        return #"{"code":"OK","message":"ok","requestId":"test","data":\#(data)}"#
    }

    private func detailJSON(path: String) -> String {
        let date = path.split(separator: "/").last.map(String.init) ?? "2026-12-26"
        switch detailStyle {
        case .enriched:
            return """
            {"businessDate":"\(date)","checkIn":{"status":"partial","plannedCount":1,"completedCount":1},"items":[{"planItemId":"p-rd","activityTypeId":"reading-1","code":"reading","name":"阅读","status":"completed"}],"mandatory":[],"optional":[],"activities":[{"id":"r-plan","activityTypeId":"reading-1","value":15,"unit":"分钟","completedAt":"\(date)T18:10:00+08:00","source":"plan","planItemId":"p-rd","businessDate":"\(date)","metricType":"minutes","isBreakthrough":false,"version":1}],"dadNote":null,"incompleteReasons":[]}
            """
        case .legacy:
            return """
            {"businessDate":"\(date)","checkIn":{"status":"partial","plannedCount":1,"completedCount":1},"items":[],"mandatory":[],"optional":[],"activities":[{"id":"r-legacy","activity_type_id":"rope-1","value":20,"unit":"个","completed_at":"\(date)T18:00:00+08:00","is_breakthrough":false,"version":1}],"dadNote":null}
            """
        case .emptyReasons:
            return """
            {"businessDate":"\(date)","checkIn":{"status":"pending","plannedCount":1,"completedCount":0},"items":[],"mandatory":[],"optional":[],"activities":[],"dadNote":null,"incompleteReasons":[]}
            """
        }
    }
}
