import Foundation

public struct DeviceBinding: Hashable, Sendable, Codable {
    public var deviceToken: String
    public var deviceBindingId: String
    public var familyId: String
    public var childId: String
    public var deviceId: String

    public init(deviceToken: String, deviceBindingId: String, familyId: String, childId: String, deviceId: String) {
        self.deviceToken = deviceToken
        self.deviceBindingId = deviceBindingId
        self.familyId = familyId
        self.childId = childId
        self.deviceId = deviceId
    }
}

public protocol DeviceTokenStore: Sendable {
    func load() throws -> DeviceBinding?
    func save(_ binding: DeviceBinding) throws
    func clear() throws
}

public protocol FamilyConfigStore: Sendable {
    func loadNickname() -> String?
    func saveNickname(_ nickname: String)
    func loadDadAvatarMediaId() -> String?
    func saveDadAvatarMediaId(_ mediaId: String?)
    func loadLastBusinessDateISO() -> String?
    func saveLastBusinessDateISO(_ iso: String?)
}

public protocol SnapshotStore: Sendable {
    func saveHomeJSON(_ data: Data, date: BusinessDate) throws
    func loadHomeJSON(date: BusinessDate) throws -> Data?
}

public protocol OutboxStore: Sendable {
    func upsert(_ item: OutboxRecord) throws
    func loadAll() throws -> [OutboxRecord]
    func delete(id: String) throws
    func deleteAll() throws
}

public protocol IncompleteReasonStore: Sendable {
    func save(id: String, version: Int, targetItemIds: [String], status: String) throws
    func loadActive() throws -> (id: String, version: Int, targetItemIds: [String], status: String)?
    func clear() throws
}

public struct OutboxRecord: Hashable, Sendable, Codable {
    public var id: String
    public var generation: Int
    public var sequence: Int
    public var method: String
    public var path: String
    public var payloadJSON: Data?
    public var mediaRelativePath: String?
    public var idempotencyKey: String
    public var dependsOn: String?
    public var originalTime: Date
    public var attemptCount: Int
    public var nextRetryAt: Date?
    public var state: String
    public var jobId: String?
    public var lastErrorCode: String?
    public var uploadedMediaId: String?

    public init(
        id: String,
        generation: Int,
        sequence: Int,
        method: String,
        path: String,
        payloadJSON: Data?,
        mediaRelativePath: String?,
        idempotencyKey: String,
        dependsOn: String?,
        originalTime: Date,
        attemptCount: Int,
        nextRetryAt: Date?,
        state: String,
        jobId: String?,
        lastErrorCode: String?,
        uploadedMediaId: String? = nil
    ) {
        self.id = id
        self.generation = generation
        self.sequence = sequence
        self.method = method
        self.path = path
        self.payloadJSON = payloadJSON
        self.mediaRelativePath = mediaRelativePath
        self.idempotencyKey = idempotencyKey
        self.dependsOn = dependsOn
        self.originalTime = originalTime
        self.attemptCount = attemptCount
        self.nextRetryAt = nextRetryAt
        self.state = state
        self.jobId = jobId
        self.lastErrorCode = lastErrorCode
        self.uploadedMediaId = uploadedMediaId
    }
}

public protocol HTTPTransport: Sendable {
    func send(_ request: HTTPRequest) async throws -> HTTPResponse
}

public struct HTTPRequest: Sendable {
    public var method: String
    public var path: String
    public var query: [String: String]
    public var headers: [String: String]
    public var body: Data?
    public var timeout: TimeInterval
    public var contentType: String?

    public init(
        method: String,
        path: String,
        query: [String: String] = [:],
        headers: [String: String] = [:],
        body: Data? = nil,
        timeout: TimeInterval = 30,
        contentType: String? = nil
    ) {
        self.method = method
        self.path = path
        self.query = query
        self.headers = headers
        self.body = body
        self.timeout = timeout
        self.contentType = contentType
    }
}

public struct HTTPResponse: Sendable {
    public var statusCode: Int
    public var headers: [String: String]
    public var body: Data

    public init(statusCode: Int, headers: [String: String] = [:], body: Data) {
        self.statusCode = statusCode
        self.headers = headers
        self.body = body
    }
}
