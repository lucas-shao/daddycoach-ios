import Foundation

public enum RequirementType: String, Codable, Sendable, Hashable {
    case mandatory = "MANDATORY"
    case optionalPool = "OPTIONAL_POOL"
}

public enum PlanItemStatus: String, Codable, Sendable, Hashable {
    case candidate, pending, completed, removed
}

public enum ActivityCode: String, Codable, Sendable, Hashable {
    case piano, dance, rope, juggling, math, english, custom
    case englishDaily = "english_daily"
    case reading
}

public enum ActivityCategory: String, Codable, Sendable, Hashable {
    case interest, sport, learning, custom
}

public enum MetricType: String, Codable, Sendable, Hashable {
    case count, minutes, completion, learning
}

public enum CheckInStatus: String, Codable, Sendable, Hashable {
    case unplanned, rest, pending, partial, explained, completed
}

public enum PlanState: String, Codable, Sendable, Hashable {
    case planned, rest, unplanned
}

public enum MathStage: String, Codable, Sendable, Hashable {
    case think, `try`, explain, variants, done
}

public enum MathSessionStatus: String, Codable, Sendable, Hashable {
    case inProgress = "IN_PROGRESS"
    case completed = "COMPLETED"
    case abandoned = "ABANDONED"
}

public enum MathTurnAction: String, Codable, Sendable, Hashable {
    case answer, ask, hint
    case dontKnow = "dont_know"
    case finalAnswer = "final_answer"
    case viewSolution = "view_solution"
}

public enum MathTurnSource: String, Codable, Sendable, Hashable {
    case text
    case voiceOnDevice = "voice_on_device"
    case choice
}

public enum IncompleteTargetType: String, Codable, Sendable, Hashable {
    case single
    case allRemaining = "all_remaining"
}

public enum ReasonTag: String, Codable, Sendable, Hashable {
    case lateClass = "late_class"
    case lotsOfHomework = "lots_of_homework"
    case tired

    public var label: String {
        switch self {
        case .lateClass: return "下课晚了"
        case .lotsOfHomework: return "作业多"
        case .tired: return "有点累"
        }
    }
}

public enum DadNoteContentType: String, Codable, Sendable, Hashable {
    case text = "TEXT"
    case voice = "VOICE"
    case textVoice = "TEXT_VOICE"
}

public enum MediaPurpose: String, Codable, Sendable, Hashable {
    case recognitionCrop = "RECOGNITION_CROP"
    case incompleteReasonVoice = "INCOMPLETE_REASON_VOICE"
    case dadNoteAudio = "DAD_NOTE_AUDIO"
    case englishAttemptRecording = "ENGLISH_ATTEMPT_RECORDING"
    case dadPhoto = "DAD_PHOTO"
    case dadVoiceClip = "DAD_VOICE_CLIP"
}

public enum JobStatus: String, Codable, Sendable, Hashable {
    case queued, running, succeeded, failed, timeout
}

/// 契约 §5.9 / §8.2：jobType 统一枚举，引导任务使用 MATH_GUIDE。
public enum JobType: String, Codable, Sendable, Hashable, CaseIterable {
    case recognitionOCR = "RECOGNITION_OCR"
    case mathGuide = "MATH_GUIDE"
    case variantGenerate = "VARIANT_GENERATE"
    case englishExtract = "ENGLISH_EXTRACT"
    case englishFeedback = "ENGLISH_FEEDBACK"
    case dailyGreeting = "DAILY_GREETING"
    case reportSummary = "REPORT_SUMMARY"
    case dadNoteTranscode = "DAD_NOTE_TRANSCODE"

    public static func parse(_ raw: String) -> JobType? {
        JobType(rawValue: raw)
    }
}

public enum MasteryStatus: String, Codable, Sendable, Hashable, CaseIterable {
    case pending, review, improving, mastered, uncertain

    public var label: String {
        switch self {
        case .pending: return "待练习"
        case .review: return "待巩固"
        case .improving: return "巩固中"
        case .mastered: return "已攻克"
        case .uncertain: return "暂无法判断"
        }
    }
}

public enum ChallengeBatchState: String, Codable, Sendable, Hashable {
    case available
    case noHistory = "no_history"
    case allMastered = "all_mastered"
}

public enum TimeAnomalyReason: String, Codable, Sendable, Hashable {
    case clockFuture = "CLOCK_FUTURE"
    case clockTooOld = "CLOCK_TOO_OLD"
    case crossDaySkew = "CROSS_DAY_SKEW"
}

public enum EnglishWordTone: String, Codable, Sendable, Hashable {
    case matched
    case missed
    case retry
}

public enum EnglishAccent: String, Codable, Sendable, Hashable {
    case enUS = "en-US"
    case enGB = "en-GB"
}

public enum GreetingSource: String, Codable, Sendable, Hashable {
    case codex = "CODEX"
    case fallbackBank = "FALLBACK_BANK"
}

public enum PBOutcome: String, Codable, Sendable, Hashable {
    case baseline, breakthrough, tied, normal
    case notApplicable = "not_applicable"
}

/// 契约 §3：`DadPhotoAsset.scene`
public enum DadPhotoScene: String, Codable, Sendable, Hashable {
    case avatar
    case pbCelebration = "pb_celebration"
}

/// 契约 §3：`DadVoiceClip.scene`
public enum DadVoiceScene: String, Codable, Sendable, Hashable, CaseIterable {
    case dailyGreeting = "daily_greeting"
    case mathEncourage = "math_encourage"
    case englishEncourage = "english_encourage"
    case checkin
    case pb
    case incompleteComfort = "incomplete_comfort"
}
