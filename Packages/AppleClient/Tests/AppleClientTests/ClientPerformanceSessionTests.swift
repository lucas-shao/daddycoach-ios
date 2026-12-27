import Algorithms
import Domain
import UIKit
import Wire
import XCTest
@testable import AppleClient

final class ClientPerformanceSessionTests: XCTestCase {
    @MainActor
    func testPersistedAvatarLoadsFromDiskBeforeBootstrapAndClearsOnUnbind() async throws {
        let familyStore = MemoryFamilyStore(avatarMediaId: "media-avatar", businessDateISO: "2026-12-26")
        let files = MediaFileStore(root: temporaryDirectory())
        _ = try files.cacheImage(mediaId: "media-avatar", data: samplePNG())
        let transport = RecordingTransport()
        let session = makeBoundSession(familyStore: familyStore, transport: transport, files: files)

        session.prepareColdStartPresentation()
        await session.loadDadAvatarImage()

        XCTAssertEqual(session.dadAvatarMediaId, "media-avatar")
        XCTAssertNotNil(session.dadAvatarImage)
        XCTAssertEqual(transport.count(containing: "/family/bootstrap"), 0)

        await session.revokeLocal()
        XCTAssertNil(session.dadAvatarMediaId)
        XCTAssertNil(session.dadAvatarImage)
        XCTAssertNil(familyStore.loadDadAvatarMediaId())
        XCTAssertNil(familyStore.loadLastBusinessDateISO())
    }

    @MainActor
    func testConcurrentLoadPrivateImageDownloadsOnce() async throws {
        let files = MediaFileStore(root: temporaryDirectory())
        let session = makeBoundSession(
            familyStore: MemoryFamilyStore(),
            transport: RecordingTransport(),
            files: files
        )
        let counter = DownloadCounter()
        let png = samplePNG()
        session.imageDownloadHandler = { _ in
            await counter.increment()
            try await Task.sleep(nanoseconds: 150_000_000)
            return png
        }

        async let first = session.loadPrivateImage(mediaId: "media-shared")
        async let second = session.loadPrivateImage(mediaId: "media-shared")
        async let third = session.loadPrivateImage(mediaId: "media-shared")
        let images = await (first, second, third)

        XCTAssertNotNil(images.0)
        XCTAssertNotNil(images.1)
        XCTAssertNotNil(images.2)
        let downloadCount = await counter.value
        XCTAssertEqual(downloadCount, 1)
        XCTAssertNotNil(session.dadImageCache["media-shared"])
    }

    @MainActor
    func testConcurrentRefreshHomeCoalescesAndCrossMonthWeeksFetchBothMonths() async throws {
        let transport = RecordingTransport(delayNanoseconds: 120_000_000, businessDateISO: "2027-01-01")
        let session = makeBoundSession(
            familyStore: MemoryFamilyStore(businessDateISO: "2027-01-01"),
            transport: transport,
            files: MediaFileStore(root: temporaryDirectory())
        )

        async let first: Void = session.refreshHome()
        async let second: Void = session.refreshHome()
        _ = await (first, second)

        XCTAssertEqual(transport.count(containing: "/home"), 1)
        XCTAssertEqual(Set(transport.monthsRequested()), Set(["2026-12", "2027-01"]))
        XCTAssertGreaterThanOrEqual(transport.count(containing: "/activity-types"), 1)
        XCTAssertGreaterThanOrEqual(transport.count(containing: "/activity-records"), 1)
    }

    @MainActor
    func testSuccessfulRecordShowsCelebrationBeforeHomeRefreshFinishes() async throws {
        let transport = RecordingTransport(delayHomeAfterRecord: true, businessDateISO: "2026-12-26")
        let session = makeBoundSession(
            familyStore: MemoryFamilyStore(businessDateISO: "2026-12-26"),
            transport: transport,
            files: MediaFileStore(root: temporaryDirectory())
        )
        session.home = try decodeHome()
        session.celebrationPhotoImage = UIImage(data: samplePNG())

        let response = try decodeRecordResponse(pbOutcome: "breakthrough")
        let started = Date()
        await session.applySuccessfulRecord(response, metricType: "count")
        let elapsed = Date().timeIntervalSince(started)

        XCTAssertLessThan(elapsed, 0.8, "celebration should not wait for delayed home refresh")
        if case .celebration = session.overlay {
            XCTAssertTrue(true)
        } else {
            XCTFail("expected celebration overlay, got \(String(describing: session.overlay))")
        }
        XCTAssertNotNil(session.celebrationPhotoImage)
        XCTAssertEqual(session.todayActivityRecords.first?.id, "r-pb")
        XCTAssertEqual(session.home?.plan.items?.first?.status, "completed")
    }

    @MainActor
    func testCachedHomeSnapshotRendersWithoutWaitingForNetwork() throws {
        let container = try PersistenceSchema.makeContainer(inMemory: true)
        let store = SwiftDataSnapshotStore(container: container)
        let home = try decodeHome()
        try store.saveHomeJSON(try JSONEncoder().encode(home), date: home.businessDate)

        let session = AppSession(
            tokenStore: boundTokenStore(),
            familyStore: MemoryFamilyStore(businessDateISO: "2026-12-26"),
            transport: RecordingTransport(businessDateISO: "2026-12-26"),
            container: container,
            files: MediaFileStore(root: temporaryDirectory())
        )
        session.prepareColdStartPresentation()
        XCTAssertEqual(session.home?.greeting.greetingText, "每一次坚持都值得开心")
        XCTAssertEqual(session.home?.plan.items?.first?.name, "阅读")
    }

    @MainActor
    private func makeBoundSession(
        familyStore: MemoryFamilyStore,
        transport: RecordingTransport,
        files: MediaFileStore
    ) -> AppSession {
        AppSession(
            tokenStore: boundTokenStore(),
            familyStore: familyStore,
            transport: transport,
            files: files
        )
    }

    private func boundTokenStore() -> InMemoryTokenStore {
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
        return store
    }

    private func temporaryDirectory() -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("dc-p0-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    private func samplePNG() -> Data {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 12, height: 12))
        let image = renderer.image { context in
            UIColor.orange.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 12, height: 12))
        }
        return image.pngData() ?? Data()
    }

    private func decodeHome() throws -> HomeDTO {
        try JSONDecoder().decode(HomeDTO.self, from: Data(Self.homeJSON.utf8))
    }

    private func decodeRecordResponse(pbOutcome: String) throws -> ActivityRecordResponse {
        let json = """
        {"record":{"id":"r-pb","activityTypeId":"read-1","name":"阅读","value":20,"unit":"分钟","completedAt":"2026-12-26T18:00:00+08:00","businessDate":"2026-12-26","source":"plan","isBreakthrough":true,"version":1},"personalBest":null,"pbOutcome":"\(pbOutcome)","breakthroughEvent":{"id":"evt-1","previousValue":10,"newValue":20,"delta":10,"unit":"分钟"},"checkIn":{"status":"partial","plannedCount":1,"completedCount":1,"checkedInAt":null,"streakDays":2,"version":2},"affectedTasks":[{"planItemId":"p-rd","status":"completed"}],"celebration":{"eventId":"evt-1","photo":null,"voiceClip":null,"alsoCheckedIn":false}}
        """
        return try JSONDecoder().decode(ActivityRecordResponse.self, from: Data(json.utf8))
    }

    static let homeJSON = """
    {"businessDate":"2026-12-26","greeting":{"date":"2026-12-26","greetingText":"每一次坚持都值得开心","quoteText":"慢慢来","quoteAuthor":"爸爸","funnyTwist":"先喝口水","source":"FALLBACK_BANK"},"dadNote":null,"plan":{"state":"planned","items":[{"planItemId":"p-rd","activityTypeId":"read-1","code":"reading","name":"阅读","status":"pending","explained":false,"completedLater":false}],"mandatory":[],"optional":[]},"checkIn":{"status":"pending","plannedCount":1,"completedCount":0,"checkedInAt":null,"streakDays":1,"version":1},"optionalAssignment":null,"incompleteReasons":[]}
    """
}

actor DownloadCounter {
    private(set) var value = 0
    func increment() { value += 1 }
}

final class RecordingTransport: HTTPTransport, @unchecked Sendable {
    private let lock = NSLock()
    private var paths: [String] = []
    private var recordedMonths: [String] = []
    private let delayNanoseconds: UInt64
    private let delayHomeAfterRecord: Bool
    private let businessDateISO: String
    private var recordPosted = false

    init(
        delayNanoseconds: UInt64 = 0,
        delayHomeAfterRecord: Bool = false,
        businessDateISO: String = "2026-12-26"
    ) {
        self.delayNanoseconds = delayNanoseconds
        self.delayHomeAfterRecord = delayHomeAfterRecord
        self.businessDateISO = businessDateISO
    }

    func send(_ request: HTTPRequest) async throws -> HTTPResponse {
        let shouldDelayHome = record(request)
        if delayNanoseconds > 0, request.path.contains("/home") {
            try await Task.sleep(nanoseconds: delayNanoseconds)
        }
        if shouldDelayHome {
            try await Task.sleep(nanoseconds: 2_000_000_000)
        }
        return HTTPResponse(statusCode: 200, body: Data(envelope(for: request).utf8))
    }

    func count(containing fragment: String) -> Int {
        withLock { paths.filter { $0.contains(fragment) }.count }
    }

    func monthsRequested() -> [String] {
        withLock { recordedMonths }
    }

    private func record(_ request: HTTPRequest) -> Bool {
        withLock {
            paths.append("\(request.method) \(request.path)")
            if request.path.contains("/check-ins"), let month = request.query["month"] {
                recordedMonths.append(month)
            }
            let shouldDelayHome = delayHomeAfterRecord && recordPosted && request.path.contains("/home")
            if request.method == "POST", request.path.contains("/activity-records") {
                recordPosted = true
            }
            return shouldDelayHome
        }
    }

    private func withLock<T>(_ body: () -> T) -> T {
        lock.lock()
        defer { lock.unlock() }
        return body()
    }

    private func envelope(for request: HTTPRequest) -> String {
        let data: String
        if request.path.contains("/family/bootstrap") {
            data = """
            {"serverBusinessDate":"\(businessDateISO)","family":{"name":"测试家庭","timezone":"Asia/Shanghai","privacyConfirmedAt":null,"settingsVersion":1},"child":{"id":"child","nickname":"小树","grade":3,"englishAccent":"en-US","mathScope":"grade3"},"dadAvatar":{"id":"avatar-1","mediaId":"media-avatar","version":1},"dadPhotos":[],"encouragementClipsByScene":{},"activityTypesVersion":1,"assetsVersion":1,"features":{"whisperDeployed":false,"dadNoteTranscriptionAvailable":false}}
            """
        } else if request.path.contains("/home") {
            data = ClientPerformanceSessionTests.homeJSON.replacingOccurrences(of: "2026-12-26", with: businessDateISO)
        } else if request.path.contains("/activity-types") {
            data = #"{"items":[],"nextCursor":null}"#
        } else if request.path.contains("/activity-records") {
            data = #"{"items":[],"nextCursor":null}"#
        } else if request.path.contains("/check-ins") {
            let month = request.query["month"] ?? String(businessDateISO.prefix(7))
            data = #"{"month":"\#(month)","streakDays":1,"monthCompletedDays":1,"days":[]}"#
        } else {
            data = "{}"
        }
        return #"{"code":"OK","message":"ok","requestId":"test","data":\#(data)}"#
    }
}
