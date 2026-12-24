import Foundation

public struct FieldError: Codable, Sendable, Hashable {
    public var field: String
    public var reason: String

    public init(field: String, reason: String) {
        self.field = field
        self.reason = reason
    }
}

public struct Envelope<T: Decodable>: Decodable {
    public var code: String
    public var message: String
    public var data: T?
    public var requestId: String
    public var errors: [FieldError]?
}

public struct EmptyData: Codable, Sendable, Hashable {
    public init() {}
}

public struct JobTicket: Codable, Sendable, Hashable {
    public var jobId: String
    public var status: String?
    public var pollAfterMs: Int?
    public var recognitionId: String?

    public init(jobId: String, status: String? = nil, pollAfterMs: Int? = nil, recognitionId: String? = nil) {
        self.jobId = jobId
        self.status = status
        self.pollAfterMs = pollAfterMs
        self.recognitionId = recognitionId
    }
}

public enum Delivery<Value: Sendable>: Sendable {
    case finished(Value)
    case accepted(JobTicket)
}

public struct APIErrorPayload: Codable, Sendable, Equatable {
    public var currentVersion: Int?
    public var serverBusinessDate: String?
    public var requiresConfirm: Bool?
    public var allowedActions: [String]?
    public var confirmToken: String?
    public var timeAnomalyConfirmToken: String?
    public var clientCompletedAt: String?
    public var serverNow: String?
    public var suggestedBusinessDate: String?
    public var reason: String?
    public var message: String?
    public var current: JSONValue?

    public init(
        currentVersion: Int? = nil,
        serverBusinessDate: String? = nil,
        requiresConfirm: Bool? = nil,
        allowedActions: [String]? = nil,
        confirmToken: String? = nil,
        timeAnomalyConfirmToken: String? = nil,
        clientCompletedAt: String? = nil,
        serverNow: String? = nil,
        suggestedBusinessDate: String? = nil,
        reason: String? = nil,
        message: String? = nil,
        current: JSONValue? = nil
    ) {
        self.currentVersion = currentVersion
        self.serverBusinessDate = serverBusinessDate
        self.requiresConfirm = requiresConfirm
        self.allowedActions = allowedActions
        self.confirmToken = confirmToken
        self.timeAnomalyConfirmToken = timeAnomalyConfirmToken
        self.clientCompletedAt = clientCompletedAt
        self.serverNow = serverNow
        self.suggestedBusinessDate = suggestedBusinessDate
        self.reason = reason
        self.message = message
        self.current = current
    }

    public var resolvedTimeAnomalyToken: String? {
        let primary = timeAnomalyConfirmToken?.trimmingCharacters(in: .whitespacesAndNewlines)
        if let primary, !primary.isEmpty { return primary }
        let fallback = confirmToken?.trimmingCharacters(in: .whitespacesAndNewlines)
        if let fallback, !fallback.isEmpty { return fallback }
        return nil
    }
}

public enum JSONValue: Codable, Sendable, Hashable {
    case string(String)
    case number(Double)
    case bool(Bool)
    case object([String: JSONValue])
    case array([JSONValue])
    case null

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() { self = .null; return }
        if let value = try? container.decode(Bool.self) { self = .bool(value); return }
        if let value = try? container.decode(Double.self) { self = .number(value); return }
        if let value = try? container.decode(String.self) { self = .string(value); return }
        if let value = try? container.decode([String: JSONValue].self) { self = .object(value); return }
        if let value = try? container.decode([JSONValue].self) { self = .array(value); return }
        throw DecodingError.dataCorruptedError(in: container, debugDescription: "Unsupported JSON")
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .string(let value): try container.encode(value)
        case .number(let value): try container.encode(value)
        case .bool(let value): try container.encode(value)
        case .object(let value): try container.encode(value)
        case .array(let value): try container.encode(value)
        case .null: try container.encodeNil()
        }
    }
}

public struct AIStatusDTO: Codable, Sendable, Hashable {
    public var status: String
    public var reason: String?
    public var retryable: Bool?

    public init(status: String, reason: String? = nil, retryable: Bool? = nil) {
        self.status = status
        self.reason = reason
        self.retryable = retryable
    }

    public var isDegraded: Bool { status == "degraded" }
}

public struct PageDTO<Item: Codable & Sendable>: Codable, Sendable {
    public var items: [Item]
    public var nextCursor: String?
}
