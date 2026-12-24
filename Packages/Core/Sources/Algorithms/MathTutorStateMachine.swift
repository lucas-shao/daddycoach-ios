import Domain
import Foundation
import Wire

public enum MathTutorPhase: String, Sendable, Hashable, Codable {
    case idle
    case capturing
    case selecting
    case cropping
    case recognizing
    case confirmingText
    case tutoring
    case variants
    case practicing
    case done
    case degraded
}

public struct MathTutorOption: Hashable, Sendable, Codable {
    public var id: String
    public var text: String
    public init(id: String, text: String) {
        self.id = id
        self.text = text
    }
}

public struct MathTutorVariant: Hashable, Sendable, Codable {
    public var id: String
    public var question: String
    public var unit: String?
    public var optional: Bool
    public init(id: String, question: String, unit: String? = nil, optional: Bool = false) {
        self.id = id
        self.question = question
        self.unit = unit
        self.optional = optional
    }
}

public struct MathTutorState: Hashable, Sendable {
    public var phase: MathTutorPhase
    public var sessionId: String?
    public var status: String
    public var stage: String
    public var stepIndex: Int
    public var version: Int
    public var hasAnswered: Bool
    public var questionText: String
    public var turnQuestion: String
    public var options: [MathTutorOption]
    public var allowedActions: [String]
    public var selectedOptionId: String?
    public var draftText: String
    public var voiceDraft: String
    public var awaitingVoiceConfirm: Bool
    public var hintLevel: Int
    public var aiStatus: String?
    public var degradedMessage: String?
    public var requiresSwitchConfirm: Bool
    public var pendingReplaceSessionId: String?
    public var variants: [MathTutorVariant]
    public var currentVariantId: String?
    public var lastFeedback: String?
    public var solutionUnlocked: Bool
    public var recognitionId: String?
    public var jobId: String?

    public static let empty = MathTutorState(
        phase: .idle,
        sessionId: nil,
        status: MathSessionStatus.inProgress.rawValue,
        stage: MathStage.think.rawValue,
        stepIndex: 1,
        version: 0,
        hasAnswered: false,
        questionText: "",
        turnQuestion: "",
        options: [],
        allowedActions: [],
        selectedOptionId: nil,
        draftText: "",
        voiceDraft: "",
        awaitingVoiceConfirm: false,
        hintLevel: 0,
        aiStatus: nil,
        degradedMessage: nil,
        requiresSwitchConfirm: false,
        pendingReplaceSessionId: nil,
        variants: [],
        currentVariantId: nil,
        lastFeedback: nil,
        solutionUnlocked: false,
        recognitionId: nil,
        jobId: nil
    )

    public var isDegraded: Bool { AIDegradation.isDegraded(status: aiStatus) || phase == .degraded }

    public var needsSwitchConfirm: Bool {
        MathSwitchPolicy.requiresConfirm(status: status, stage: stage, hasAnswered: hasAnswered)
    }
}

public enum MathTutorEvent: Sendable {
    case startCapture
    case imageReady
    case selectionAccepted
    case cropReady
    case recognitionQueued(recognitionId: String, jobId: String)
    case recognitionReady(text: String)
    case textEdited(String)
    case confirmQuestion
    case sessionLoaded(
        sessionId: String,
        status: String,
        stage: String,
        version: Int,
        questionText: String,
        turnQuestion: String,
        options: [MathTutorOption],
        allowedActions: [String],
        hintLevel: Int,
        hasAnswered: Bool,
        aiStatus: String?
    )
    case selectOption(String)
    case draftChanged(String)
    case voiceDraftReady(String)
    case confirmVoiceAsk
    case cancelVoiceAsk
    case turnApplied(
        status: String,
        stage: String,
        version: Int,
        turnQuestion: String,
        options: [MathTutorOption],
        allowedActions: [String],
        hintLevel: Int,
        feedback: String?,
        aiStatus: String?,
        unlocked: Bool
    )
    case requestSwitch
    case confirmSwitch
    case cancelSwitch
    case serverRequiresSwitchConfirm
    case switchCompletedKeepingOldInProgress
    case variantsLoaded([MathTutorVariant], aiStatus: String?)
    case openVariant(String)
    case variantFeedback(String, aiStatus: String?)
    case finish
    case markDegraded(reason: String?)
    case retryFromDegraded
    case jobFailedDegraded(message: String?)
}

public enum MathTutorStateMachine {
    public static func stepIndex(stage: String) -> Int {
        switch stage {
        case MathStage.think.rawValue: return 1
        case MathStage.try.rawValue: return 2
        case MathStage.explain.rawValue: return 3
        case MathStage.variants.rawValue: return 4
        case MathStage.done.rawValue: return 5
        default: return 1
        }
    }

    public static func reduce(state: MathTutorState, event: MathTutorEvent) -> MathTutorState {
        var next = state
        switch event {
        case .startCapture:
            next.phase = .capturing
        case .imageReady:
            next.phase = .selecting
        case .selectionAccepted:
            next.phase = .cropping
        case .cropReady:
            next.phase = .recognizing
        case .recognitionQueued(let recognitionId, let jobId):
            next.phase = .recognizing
            next.recognitionId = recognitionId
            next.jobId = jobId
        case .recognitionReady(let text):
            next.phase = .confirmingText
            next.questionText = text
            next.jobId = nil
        case .textEdited(let text):
            next.questionText = text
        case .confirmQuestion:
            next.phase = .tutoring
        case .sessionLoaded(
            let sessionId, let status, let stage, let version, let questionText,
            let turnQuestion, let options, let allowedActions, let hintLevel, let hasAnswered, let aiStatus
        ):
            next.sessionId = sessionId
            next.status = status
            next.stage = stage
            next.stepIndex = stepIndex(stage: stage)
            next.version = version
            next.questionText = questionText
            next.turnQuestion = turnQuestion
            next.options = options
            next.allowedActions = allowedActions
            next.hintLevel = hintLevel
            next.hasAnswered = hasAnswered
            next.aiStatus = aiStatus
            next.requiresSwitchConfirm = false
            next.pendingReplaceSessionId = nil
            if AIDegradation.isDegraded(status: aiStatus) {
                next.phase = .degraded
                next.degradedMessage = ProductCopy.aiBusy
            } else if stage == MathStage.variants.rawValue {
                next.phase = .variants
            } else if stage == MathStage.done.rawValue || status == MathSessionStatus.completed.rawValue {
                next.phase = .done
            } else {
                next.phase = .tutoring
            }
        case .selectOption(let id):
            next.selectedOptionId = id
        case .draftChanged(let text):
            next.draftText = text
        case .voiceDraftReady(let text):
            next.voiceDraft = text
            next.awaitingVoiceConfirm = true
        case .confirmVoiceAsk:
            next.draftText = next.voiceDraft
            next.awaitingVoiceConfirm = false
        case .cancelVoiceAsk:
            next.voiceDraft = ""
            next.awaitingVoiceConfirm = false
        case .turnApplied(
            let status, let stage, let version, let turnQuestion, let options,
            let allowedActions, let hintLevel, let feedback, let aiStatus, let unlocked
        ):
            next.status = status
            next.stage = stage
            next.stepIndex = stepIndex(stage: stage)
            next.version = version
            next.turnQuestion = turnQuestion
            next.options = options
            next.allowedActions = allowedActions
            next.hintLevel = hintLevel
            next.lastFeedback = feedback
            next.aiStatus = aiStatus
            next.solutionUnlocked = unlocked
            next.hasAnswered = true
            next.selectedOptionId = nil
            next.draftText = ""
            next.voiceDraft = ""
            next.awaitingVoiceConfirm = false
            if AIDegradation.isDegraded(status: aiStatus) {
                next.phase = .degraded
                next.degradedMessage = ProductCopy.aiBusy
            } else if stage == MathStage.variants.rawValue {
                next.phase = .variants
            } else if stage == MathStage.done.rawValue || status == MathSessionStatus.completed.rawValue {
                next.phase = .done
            } else {
                next.phase = .tutoring
            }
        case .requestSwitch:
            if next.needsSwitchConfirm {
                next.requiresSwitchConfirm = true
                next.pendingReplaceSessionId = next.sessionId
            } else {
                next.requiresSwitchConfirm = false
                next.pendingReplaceSessionId = next.sessionId
                next.phase = .capturing
            }
        case .confirmSwitch:
            next.requiresSwitchConfirm = false
            next.phase = .capturing
        case .cancelSwitch:
            next.requiresSwitchConfirm = false
            next.pendingReplaceSessionId = nil
        case .serverRequiresSwitchConfirm:
            next.requiresSwitchConfirm = true
            next.pendingReplaceSessionId = next.sessionId ?? next.pendingReplaceSessionId
        case .switchCompletedKeepingOldInProgress:
            // 原题保持 IN_PROGRESS，由服务端 replacedSession 回执确认；客户端不强制关闭。
            next.requiresSwitchConfirm = false
            next.pendingReplaceSessionId = nil
        case .variantsLoaded(let items, let aiStatus):
            next.variants = items
            next.aiStatus = aiStatus
            next.phase = items.isEmpty && AIDegradation.isDegraded(status: aiStatus) ? .degraded : .variants
            if next.phase == .degraded {
                next.degradedMessage = ProductCopy.aiBusy
            }
        case .openVariant(let id):
            next.currentVariantId = id
            next.phase = .practicing
        case .variantFeedback(let feedback, let aiStatus):
            next.lastFeedback = feedback
            next.aiStatus = aiStatus
            if AIDegradation.isDegraded(status: aiStatus) {
                next.phase = .degraded
                next.degradedMessage = ProductCopy.aiBusy
            }
        case .finish:
            next.phase = .done
            next.status = MathSessionStatus.completed.rawValue
            next.stage = MathStage.done.rawValue
            next.stepIndex = 5
        case .markDegraded(let reason):
            next.phase = .degraded
            next.aiStatus = "degraded"
            next.degradedMessage = reason?.isEmpty == false ? reason : ProductCopy.aiBusy
        case .retryFromDegraded:
            next.phase = next.sessionId == nil ? .confirmingText : .tutoring
            next.degradedMessage = nil
        case .jobFailedDegraded(let message):
            next.phase = .degraded
            next.aiStatus = "degraded"
            next.degradedMessage = message ?? ProductCopy.aiBusy
            next.jobId = nil
        }
        return next
    }
}

public enum VoiceAskPolicy {
    /// B2：确认前不提交；提交体只有文本，source = voice_on_device。
    public static func confirmedTurn(version: Int, draft: String) -> MathTurnRequest? {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }
        return MathTurnRequest.voiceAsk(version: version, confirmedText: text)
    }

    public static func payloadContainsAudio(_ json: String) -> Bool {
        let lowered = json.lowercased()
        return lowered.contains("audio") || lowered.contains("recording") || lowered.contains(".m4a")
    }
}
