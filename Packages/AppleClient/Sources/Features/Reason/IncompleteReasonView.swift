import Algorithms
import Domain
import SwiftUI

public struct IncompleteReasonView: View {
    @Bindable var session: AppSession
    let scope: IncompleteScope
    @State private var confirmTag: ReasonTag?

    public init(session: AppSession, scope: IncompleteScope = .allRemaining) {
        self.session = session
        self.scope = scope
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("今天完不成？告诉爸爸")
                    .font(DesignTokens.FontToken.cardTitle)
                Spacer()
                Button("取消") { session.overlay = nil }
            }
            Text("说说原因就好，爸爸不会追问。选好要说明的项目：")
                .font(DesignTokens.FontToken.caption)
                .foregroundStyle(DesignTokens.ColorToken.secondary)
            HStack {
                scopeChip("这一项", selected: isSingle)
                scopeChip(allRemainingTitle, selected: !isSingle)
            }
            HStack {
                ForEach(unfinishedNames, id: \.self) { name in
                    DCBadge(name, tone: .amber)
                }
            }
            if !session.canSubmitIncompleteReasonNow {
                DCDegradedBanner(IncompleteReasonPolicy.nothingToExplainCopy)
                DCButton("知道了", kind: .secondary) { session.overlay = nil }
            } else {
                HStack(alignment: .top, spacing: 20) {
                    VStack(spacing: 12) {
                        Button {
                            Task {
                                if session.isRecordingReason {
                                    session.stopReasonRecording()
                                } else {
                                    await session.startReasonRecording()
                                }
                            }
                        } label: {
                            Image(systemName: session.isRecordingReason ? "stop.fill" : "mic.fill")
                                .font(.system(size: 32))
                                .foregroundStyle(.white)
                                .frame(width: DesignTokens.Touch.micDiameter, height: DesignTokens.Touch.micDiameter)
                                .background(DesignTokens.ColorToken.honey)
                                .clipShape(Circle())
                        }
                        Text(session.isRecordingReason ? "正在听你说" : "点一下，说一句")
                        Text("最长 30 秒 · 确认后爸爸才能看到")
                            .font(DesignTokens.FontToken.caption)
                            .foregroundStyle(DesignTokens.ColorToken.secondary)
                        waveform
                        if session.incompleteVoicePath != nil {
                            HStack {
                                Button("回听") { session.playReasonPreview() }
                                Button("重录") { Task { await session.startReasonRecording() } }
                                Button("转成文字") { Task { await session.transcribeReason() } }
                            }
                        }
                        if !session.incompleteDraftTranscript.isEmpty {
                            TextField("可以改一改听到的文字", text: $session.incompleteDraftTranscript)
                                .textFieldStyle(.roundedBorder)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    VStack(alignment: .leading, spacing: 12) {
                        Text("不方便说话？选一个")
                        HStack {
                            ForEach([ReasonTag.lateClass, .lotsOfHomework, .tired], id: \.self) { tag in
                                Button(tag.label) { confirmTag = tag }
                                    .padding(.horizontal, 12)
                                    .frame(height: 40)
                                    .background(DesignTokens.ColorToken.amberFill)
                                    .clipShape(Capsule())
                            }
                        }
                        Text("选好后还要再确认一次才会发给爸爸")
                            .font(DesignTokens.FontToken.caption)
                            .foregroundStyle(DesignTokens.ColorToken.secondary)
                        if let tag = confirmTag {
                            DCButton("确认发送「\(tag.label)」", kind: .dad) {
                                Task { await session.submitIncompleteReason(tag: tag, scope: scope) }
                            }
                        }
                        DCButton("发送给爸爸", kind: .dad) {
                            Task { await session.submitIncompleteReason(tag: session.incompleteDraftTag, scope: scope) }
                        }
                    }
                }
            }
            if let guide = session.permissionGuide {
                DCDegradedBanner(guide)
            }
        }
        .padding(28)
    }

    private var isSingle: Bool {
        if case .single = scope { return true }
        return false
    }

    private var unfinishedNames: [String] {
        IncompleteReasonPolicy.remainingItems(session.incompletePlanItemStates).map(\.name)
    }

    private var allRemainingTitle: String {
        "剩余全部 · \(session.remainingIncompleteCount) 项"
    }

    private var waveform: some View {
        HStack(alignment: .center, spacing: 3) {
            ForEach(Array(session.recordingLevels.enumerated()), id: \.offset) { _, level in
                Capsule()
                    .fill(DesignTokens.ColorToken.dad)
                    .frame(width: 4, height: CGFloat(8 + level * 28))
            }
        }
        .frame(height: 40)
    }

    private func scopeChip(_ title: String, selected: Bool) -> some View {
        Text(title)
            .padding(.horizontal, 16)
            .frame(height: 40)
            .background(selected ? DesignTokens.ColorToken.amberFill : DesignTokens.ColorToken.surface)
            .clipShape(Capsule())
            .overlay(Capsule().stroke(selected ? DesignTokens.ColorToken.dad : DesignTokens.ColorToken.stroke, lineWidth: 1))
    }
}
