import Foundation

public struct WordSample: Sendable, Hashable {
    public var text: String
    public var start: Double
    public var duration: Double
    public var confidence: Double?

    public init(text: String, start: Double, duration: Double, confidence: Double?) {
        self.text = text
        self.start = start
        self.duration = duration
        self.confidence = confidence
    }
}

public struct SignalSummary: Sendable, Hashable {
    public var durationSec: Double
    public var voicedRatio: Double
    public var peakToAverage: Double
    public var noiseFloor: Double
    public var decoded: Bool

    public init(durationSec: Double, voicedRatio: Double, peakToAverage: Double, noiseFloor: Double, decoded: Bool) {
        self.durationSec = durationSec
        self.voicedRatio = voicedRatio
        self.peakToAverage = peakToAverage
        self.noiseFloor = noiseFloor
        self.decoded = decoded
    }
}

public enum AlignmentValidity: String, Sendable, Hashable {
    case valid
    case silent
    case noise
    case tooShort = "too_short"
    case mismatch
}

public struct AlignedWord: Sendable, Hashable {
    public var target: String?
    public var recognized: String?
    public var confidence: Double?
    public var match: Bool
}

public struct AlignmentResult: Sendable, Hashable {
    public var validity: AlignmentValidity
    public var pairs: [AlignedWord]
    public var matchedCount: Int
    public var targetCount: Int
    public var accuracy: Int?
    public var wordConfidencesTrusted: Bool
}

public protocol WordAligning {
    func align(target: String, samples: [WordSample], signal: SignalSummary) -> AlignmentResult
}

public struct WordAligner: WordAligning {
    public var calibrated: Bool
    public var minDuration: Double
    public var minVoicedRatio: Double

    public init(calibrated: Bool = false, minDuration: Double = 0.6, minVoicedRatio: Double = 0.15) {
        self.calibrated = calibrated
        self.minDuration = minDuration
        self.minVoicedRatio = minVoicedRatio
    }

    public func align(target: String, samples: [WordSample], signal: SignalSummary) -> AlignmentResult {
        let targetWords = Tokenizer.tokenize(target)
        let recognizedWords = samples.flatMap { Tokenizer.tokenize($0.text) }

        if !signal.decoded {
            return empty(validity: .mismatch, targetCount: targetWords.count)
        }
        if signal.durationSec < minDuration {
            return empty(validity: .tooShort, targetCount: targetWords.count)
        }
        if signal.voicedRatio < minVoicedRatio {
            return empty(validity: .silent, targetCount: targetWords.count)
        }
        if signal.peakToAverage < 1.2 && signal.noiseFloor > 0.4 {
            return empty(validity: .noise, targetCount: targetWords.count)
        }
        if targetWords.isEmpty {
            return empty(validity: .mismatch, targetCount: 0)
        }

        let ops = levenshtein(targetWords, recognizedWords)
        var pairs: [AlignedWord] = []
        var matched = 0
        var recognizedIndex = 0
        var confidences: [Double] = []

        for op in ops {
            switch op {
            case .match(let t, let r):
                let conf = confidence(forRecognizedIndex: recognizedIndex, samples: samples)
                if let conf { confidences.append(conf) }
                pairs.append(AlignedWord(target: t, recognized: r, confidence: conf, match: true))
                matched += 1
                recognizedIndex += 1
            case .substitute(let t, let r):
                let conf = confidence(forRecognizedIndex: recognizedIndex, samples: samples)
                if let conf { confidences.append(conf) }
                pairs.append(AlignedWord(target: t, recognized: r, confidence: conf, match: false))
                recognizedIndex += 1
            case .delete(let t):
                pairs.append(AlignedWord(target: t, recognized: nil, confidence: nil, match: false))
            case .insert(let r):
                let conf = confidence(forRecognizedIndex: recognizedIndex, samples: samples)
                pairs.append(AlignedWord(target: nil, recognized: r, confidence: conf, match: false))
                recognizedIndex += 1
            }
        }

        let coverage = Double(recognizedWords.count) / Double(max(targetWords.count, 1))
        if coverage < 0.3 || coverage > 2.5 {
            return AlignmentResult(
                validity: .mismatch,
                pairs: pairs,
                matchedCount: matched,
                targetCount: targetWords.count,
                accuracy: nil,
                wordConfidencesTrusted: false
            )
        }

        let trusted = calibrated && confidencesAreTrustworthy(samples: samples, collected: confidences)
        let accuracy: Int?
        if trusted {
            accuracy = Int((100.0 * Double(matched) / Double(targetWords.count)).rounded())
        } else {
            accuracy = nil
        }

        return AlignmentResult(
            validity: .valid,
            pairs: pairs,
            matchedCount: matched,
            targetCount: targetWords.count,
            accuracy: accuracy,
            wordConfidencesTrusted: trusted
        )
    }

    private func empty(validity: AlignmentValidity, targetCount: Int) -> AlignmentResult {
        AlignmentResult(
            validity: validity,
            pairs: [],
            matchedCount: 0,
            targetCount: targetCount,
            accuracy: nil,
            wordConfidencesTrusted: false
        )
    }

    private func confidence(forRecognizedIndex index: Int, samples: [WordSample]) -> Double? {
        var cursor = 0
        for sample in samples {
            let words = Tokenizer.tokenize(sample.text)
            if index < cursor + words.count {
                // 无法一一映射的多词段不复制置信度
                if words.count != 1 { return nil }
                return sample.confidence
            }
            cursor += words.count
        }
        return nil
    }

    private func confidencesAreTrustworthy(samples: [WordSample], collected: [Double]) -> Bool {
        guard !samples.isEmpty else { return false }
        let values = samples.compactMap(\.confidence)
        guard values.count == samples.count else { return false }
        guard values.allSatisfy({ $0.isFinite && $0 >= 0 && $0 <= 1 }) else { return false }
        if values.allSatisfy({ $0 == 0 }) { return false }
        return !collected.isEmpty
    }

    private enum Op {
        case match(String, String)
        case substitute(String, String)
        case delete(String)
        case insert(String)
    }

    /// 匹配 0，替换/删/插各 1。同成本优先匹配、替换、删、插。
    private func levenshtein(_ target: [String], _ recognized: [String]) -> [Op] {
        let n = target.count
        let m = recognized.count
        var dp = Array(repeating: Array(repeating: 0, count: m + 1), count: n + 1)
        var back = Array(repeating: Array(repeating: 0, count: m + 1), count: n + 1)
        // 0 diag match/sub, 1 up delete, 2 left insert
        for i in 0...n { dp[i][0] = i; if i > 0 { back[i][0] = 1 } }
        for j in 0...m { dp[0][j] = j; if j > 0 { back[0][j] = 2 } }

        for i in 1...n {
            for j in 1...m {
                let same = target[i - 1] == recognized[j - 1]
                let diag = dp[i - 1][j - 1] + (same ? 0 : 1)
                let del = dp[i - 1][j] + 1
                let ins = dp[i][j - 1] + 1
                var best = diag
                var dir = 0
                if del < best {
                    best = del
                    dir = 1
                }
                if ins < best {
                    best = ins
                    dir = 2
                }
                dp[i][j] = best
                back[i][j] = dir
            }
        }

        var ops: [Op] = []
        var i = n
        var j = m
        while i > 0 || j > 0 {
            if i > 0 && j > 0 && back[i][j] == 0 {
                if target[i - 1] == recognized[j - 1] {
                    ops.append(.match(target[i - 1], recognized[j - 1]))
                } else {
                    ops.append(.substitute(target[i - 1], recognized[j - 1]))
                }
                i -= 1
                j -= 1
            } else if i > 0 && (j == 0 || back[i][j] == 1) {
                ops.append(.delete(target[i - 1]))
                i -= 1
            } else {
                ops.append(.insert(recognized[j - 1]))
                j -= 1
            }
        }
        return ops.reversed()
    }
}

public enum Tokenizer {
    public static func tokenize(_ text: String) -> [String] {
        let normalized = normalize(text)
        var tokens: [String] = []
        var current = ""
        for scalar in normalized.unicodeScalars {
            if CharacterSet.alphanumerics.contains(scalar) || scalar == "'" {
                current.append(Character(scalar))
            } else {
                if !current.isEmpty {
                    tokens.append(stripOuterPunctuation(current))
                    current = ""
                }
            }
        }
        if !current.isEmpty {
            tokens.append(stripOuterPunctuation(current))
        }
        return tokens.filter { !$0.isEmpty }
    }

    public static func normalize(_ text: String) -> String {
        let folded = text.precomposedStringWithCompatibilityMapping.lowercased()
        return folded
            .replacingOccurrences(of: "\u{2019}", with: "'")
            .replacingOccurrences(of: "\u{2018}", with: "'")
            .replacingOccurrences(of: "\u{02BC}", with: "'")
    }

    private static func stripOuterPunctuation(_ token: String) -> String {
        var value = token
        while let first = value.first, !first.isLetter && !first.isNumber && first != "'" {
            value.removeFirst()
        }
        while let last = value.last, !last.isLetter && !last.isNumber && last != "'" {
            value.removeLast()
        }
        return value
    }
}
