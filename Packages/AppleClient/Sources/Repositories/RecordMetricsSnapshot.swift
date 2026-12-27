import Foundation

public struct RecordMetricsSnapshot: Sendable, Equatable {
    public var lastCaption: String
    public var bestCaption: String?

    public init(lastCaption: String, bestCaption: String?) {
        self.lastCaption = lastCaption
        self.bestCaption = bestCaption
    }
}
