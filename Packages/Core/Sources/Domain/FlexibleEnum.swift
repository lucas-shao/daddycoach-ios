import Foundation

/// 未知枚举值保留原串，相关写动作由调用方禁用。
public struct FlexibleEnum<Known: RawRepresentable & Hashable & Sendable>: Hashable, Sendable, Codable
where Known.RawValue == String {
    public let rawValue: String
    public var known: Known? { Known(rawValue: rawValue) }
    public var isUnknown: Bool { known == nil }

    public init(_ known: Known) {
        self.rawValue = known.rawValue
    }

    public init(rawValue: String) {
        self.rawValue = rawValue
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        self.rawValue = try container.decode(String.self)
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }
}
