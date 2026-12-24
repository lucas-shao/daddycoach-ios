import Domain
import Foundation

public struct RecognitionOCRJobResult: Codable, Sendable, Hashable {
    public var recognitionId: String
}

public struct MathGuideJobResult: Codable, Sendable, Hashable {
    public var sessionId: String
    public var turnId: String?
}

public struct VariantGenerateJobResult: Codable, Sendable, Hashable {
    public var sessionId: String?
    public var mistakeId: String?
    public var variantIds: [String]
}

public struct EnglishExtractJobResult: Codable, Sendable, Hashable {
    public var sessionId: String?
    public var recognitionId: String?
    public var texts: [String]?
}

public struct EnglishFeedbackJobResult: Codable, Sendable, Hashable {
    public var attemptId: String?
    public var feedback: String?
    public var focusWords: [FocusWordDTO]?
}

public struct DailyGreetingJobResult: Codable, Sendable, Hashable {
    public var date: String?
    public var greetingText: String?
}

public struct ReportSummaryJobResult: Codable, Sendable, Hashable {
    public var date: String?
    public var summary: String?
}

public struct DadNoteTranscodeJobResult: Codable, Sendable, Hashable {
    public var audioKey: String
    public var mediaId: String
    public var durationSec: Double
    public var status: String
}

public enum JobTypedResult: Sendable, Hashable {
    case recognitionOCR(RecognitionOCRJobResult)
    case mathGuide(MathGuideJobResult)
    case variantGenerate(VariantGenerateJobResult)
    case englishExtract(EnglishExtractJobResult)
    case englishFeedback(EnglishFeedbackJobResult)
    case dailyGreeting(DailyGreetingJobResult)
    case reportSummary(ReportSummaryJobResult)
    case dadNoteTranscode(DadNoteTranscodeJobResult)
    case unknown(jobType: String)
}

public enum JobResultDecoder {
    public static func decode(jobType: String, result: JSONValue?) -> JobTypedResult {
        guard let result, result != .null else {
            return .unknown(jobType: jobType)
        }
        let data: Data
        do {
            data = try JSONEncoder().encode(result)
        } catch {
            return .unknown(jobType: jobType)
        }
        let decoder = JSONDecoder()
        switch JobType.parse(jobType) {
        case .recognitionOCR:
            if let value = try? decoder.decode(RecognitionOCRJobResult.self, from: data) {
                return .recognitionOCR(value)
            }
        case .mathGuide:
            if let value = try? decoder.decode(MathGuideJobResult.self, from: data) {
                return .mathGuide(value)
            }
        case .variantGenerate:
            if let value = try? decoder.decode(VariantGenerateJobResult.self, from: data) {
                return .variantGenerate(value)
            }
        case .englishExtract:
            if let value = try? decoder.decode(EnglishExtractJobResult.self, from: data) {
                return .englishExtract(value)
            }
        case .englishFeedback:
            if let value = try? decoder.decode(EnglishFeedbackJobResult.self, from: data) {
                return .englishFeedback(value)
            }
        case .dailyGreeting:
            if let value = try? decoder.decode(DailyGreetingJobResult.self, from: data) {
                return .dailyGreeting(value)
            }
        case .reportSummary:
            if let value = try? decoder.decode(ReportSummaryJobResult.self, from: data) {
                return .reportSummary(value)
            }
        case .dadNoteTranscode:
            if let value = try? decoder.decode(DadNoteTranscodeJobResult.self, from: data) {
                return .dadNoteTranscode(value)
            }
        case .none:
            break
        }
        return .unknown(jobType: jobType)
    }
}

extension JobDTO {
    public var parsedType: JobType? { JobType.parse(jobType) }

    public var typedResult: JobTypedResult {
        JobResultDecoder.decode(jobType: jobType, result: result)
    }
}
