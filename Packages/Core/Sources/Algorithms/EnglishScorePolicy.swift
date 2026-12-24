import Domain
import Foundation

public struct EnglishScorePresentation: Sendable, Hashable {
    public var showsNumericScore: Bool
    public var accuracy: Int?
    public var encouragement: String
    public var wordTones: [EnglishWordTone]

    public init(showsNumericScore: Bool, accuracy: Int?, encouragement: String, wordTones: [EnglishWordTone]) {
        self.showsNumericScore = showsNumericScore
        self.accuracy = accuracy
        self.encouragement = encouragement
        self.wordTones = wordTones
    }
}

public enum EnglishScorePolicy {
    public static let untrustedEncouragement = "这次先听回放，再慢慢跟读一遍就好。"
    public static let unavailableEncouragement = "这台 iPad 暂时不能做端侧识别，可以先听示范、回听自己的跟读。"
    public static let emptyRecognitionEncouragement = "这次没有听清，可以再读一遍，先回听刚才的录音。"

    /// 无可信分红线：识别不可用、置信度不足、结果为空或对齐不可信时，禁止展示 0 分或伪造分数。
    public static func present(
        alignment: AlignmentResult,
        onDeviceAvailable: Bool,
        recognizedText: String
    ) -> EnglishScorePresentation {
        let trimmed = recognizedText.trimmingCharacters(in: .whitespacesAndNewlines)
        let tones = alignment.pairs.compactMap { pair -> EnglishWordTone? in
            guard pair.target != nil else { return nil }
            if pair.match { return .matched }
            if pair.recognized == nil { return .missed }
            return .retry
        }

        if !onDeviceAvailable {
            return EnglishScorePresentation(
                showsNumericScore: false,
                accuracy: nil,
                encouragement: unavailableEncouragement,
                wordTones: tones
            )
        }
        if trimmed.isEmpty {
            return EnglishScorePresentation(
                showsNumericScore: false,
                accuracy: nil,
                encouragement: emptyRecognitionEncouragement,
                wordTones: tones
            )
        }
        if alignment.validity != .valid || !alignment.wordConfidencesTrusted || alignment.accuracy == nil {
            return EnglishScorePresentation(
                showsNumericScore: false,
                accuracy: nil,
                encouragement: untrustedEncouragement,
                wordTones: tones
            )
        }
        return EnglishScorePresentation(
            showsNumericScore: true,
            accuracy: alignment.accuracy,
            encouragement: "朗读内容匹配度 \(alignment.accuracy ?? 0)",
            wordTones: tones
        )
    }

    public static func shouldHideScore(showsNumericScore: Bool, accuracy: Int?) -> Bool {
        !showsNumericScore || accuracy == nil
    }
}
