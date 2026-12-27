import Algorithms
import Domain
import SwiftUI

public struct IncompleteReasonView: View {
    @Bindable var session: AppSession
    let scope: IncompleteScope
    @State private var selectedQuick: String?
    @State private var limitHint: String?

    public init(session: AppSession, scope: IncompleteScope = .allRemaining) {
        self.session = session
        self.scope = scope
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text(IncompleteReasonPolicy.panelTitle)
                        .font(DesignTokens.FontToken.cardTitle)
                        .accessibilityIdentifier("reason.panel.title")
                    Spacer()
                    Button("取消") { session.overlay = nil }
                        .dcMinTouch()
                }
                Text(scopeCaption)
                    .font(DesignTokens.FontToken.caption)
                    .foregroundStyle(DesignTokens.ColorToken.secondary)
                HStack {
                    ForEach(targetNames, id: \.self) { name in
                        DCBadge(name, tone: .amber)
                    }
                }
                if session.explainedReasonHasVoice, session.explainedReasonTranscript.isEmpty, session.incompleteVoicePath == nil {
                    DCDegradedBanner(
                        "原来是一段\(session.explainedReasonDurationSec.map { " \(Int($0.rounded())) 秒" } ?? "")语音。\(IncompleteReasonPolicy.replaceVoiceHint)"
                    )
                }
                if !session.canSubmitIncompleteReasonNow {
                    DCDegradedBanner(IncompleteReasonPolicy.nothingToExplainCopy)
                    DCButton("知道了", kind: .secondary) { session.overlay = nil }
                } else {
                    Text("选一个原因，也可以自己写一句")
                        .font(DesignTokens.FontToken.caption)
                        .foregroundStyle(DesignTokens.ColorToken.secondary)
                    flexibleChips
                    VStack(alignment: .leading, spacing: 8) {
                        Text("也可以自己写一句")
                            .font(DesignTokens.FontToken.caption)
                        TextField("今天下课晚了、今天去同学家玩了…", text: $session.incompleteDraftTranscript, axis: .vertical)
                            .textFieldStyle(.roundedBorder)
                            .accessibilityIdentifier("reason.transcript")
                            .onChange(of: session.incompleteDraftTranscript) { _, next in
                                if IncompleteReasonPolicy.transcriptExceedsLimit(next) {
                                    session.incompleteDraftTranscript = IncompleteReasonPolicy.clippedTranscript(next)
                                    limitHint = "最多写 60 个字"
                                } else {
                                    limitHint = nil
                                }
                            }
                        if let limitHint {
                            Text(limitHint)
                                .font(DesignTokens.FontToken.caption)
                                .foregroundStyle(DesignTokens.ColorToken.amberInk)
                        }
                    }
                    DCButton("告诉爸爸", kind: .dad, enabled: canSend) {
                        Task { await session.submitIncompleteReason(tag: session.incompleteDraftTag, scope: .allRemaining) }
                    }
                    .accessibilityIdentifier("reason.submit")
                    DCButton("取消", kind: .secondary) { session.overlay = nil }
                }
                if let guide = session.permissionGuide {
                    DCDegradedBanner(guide)
                }
            }
            .padding(28)
        }
        .onAppear {
            if session.explainedReasonId != nil {
                session.prepareIncompleteReasonDraftForEdit()
            }
        }
    }

    private var flexibleChips: some View {
        FlexibleChipRow(options: IncompleteReasonPolicy.quickOptions, selected: selectedQuick) { option in
            if selectedQuick == option {
                selectedQuick = nil
                if session.incompleteDraftTranscript == option {
                    session.incompleteDraftTranscript = ""
                }
                if IncompleteReasonPolicy.mappedTag(forQuickOption: option) == session.incompleteDraftTag {
                    session.incompleteDraftTag = nil
                }
            } else {
                selectedQuick = option
                session.incompleteDraftTranscript = option
                session.incompleteDraftTag = IncompleteReasonPolicy.mappedTag(forQuickOption: option)
            }
        }
    }

    private var canSend: Bool {
        IncompleteReasonPolicy.canSubmit(
            voiceMediaId: nil,
            localVoicePath: session.incompleteVoicePath,
            reasonTag: session.incompleteDraftTag?.rawValue,
            transcript: session.incompleteDraftTranscript
        )
    }

    private var targetNames: [String] {
        let unfinished = session.incompletePlanItemStates.filter { $0.status != PlanItemStatus.completed.rawValue }
        return unfinished.map(\.name)
    }

    private var scopeCaption: String {
        let names = targetNames
        if names.isEmpty { return IncompleteReasonPolicy.nothingToExplainCopy }
        return "本次说明：\(names.joined(separator: "、"))"
    }
}

private struct FlexibleChipRow: View {
    let options: [String]
    let selected: String?
    let onTap: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(options, id: \.self) { option in
                Button(option) { onTap(option) }
                    .padding(.horizontal, 14)
                    .frame(height: 40)
                    .background(selected == option ? DesignTokens.ColorToken.noteFill : DesignTokens.ColorToken.surface)
                    .clipShape(Capsule())
                    .overlay(
                        Capsule().stroke(selected == option ? DesignTokens.ColorToken.dad : DesignTokens.ColorToken.stroke, lineWidth: 1)
                    )
                    .accessibilityIdentifier("reason.quick.\(option)")
            }
        }
    }
}
