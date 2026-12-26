import Algorithms
import Domain
import SwiftUI
import Wire

public struct EnglishEntryView: View {
    @Bindable var session: AppSession
    @State private var manualText = ""
    @State private var showManual = false

    public init(session: AppSession) { self.session = session }

    public var body: some View {
        HStack(alignment: .top, spacing: 20) {
            DCCard {
                VStack(spacing: 16) {
                    Image(systemName: "text.book.closed")
                        .font(.system(size: 56))
                        .foregroundStyle(DesignTokens.ColorToken.mustBlue)
                    Text("想读哪一段？拍下来圈出来")
                        .font(DesignTokens.FontToken.cardTitle)
                    Text("可以圈一个单词，也可以圈几句课文，最多圈 5 处。")
                        .font(DesignTokens.FontToken.caption)
                        .foregroundStyle(DesignTokens.ColorToken.secondary)
                    HStack {
                        DCButton("拍课本") { session.navigate(.capture(subject: .english)) }
                        DCButton("从相册选", kind: .secondary) { session.navigate(.capture(subject: .english)) }
                    }
                    Text("① 拍照  →  ② 圈出内容  →  ③ 确认文字  →  ④ 听示范、跟读")
                        .font(DesignTokens.FontToken.caption)
                        .foregroundStyle(DesignTokens.ColorToken.secondary)
                    HStack {
                        DCBadge("口音 · \(session.bootstrap?.child.englishAccent ?? "en-US")", tone: .must)
                        Button("其他方式：手动输入") { showManual = true }
                            .font(DesignTokens.FontToken.caption)
                    }
                    if showManual {
                        TextField("写下要跟读的句子", text: $manualText)
                            .textFieldStyle(.roundedBorder)
                        DCButton("开始跟读") {
                            Task { await session.startEnglishSession(source: "manual", text: manualText) }
                        }
                    }
                }
                .frame(maxWidth: .infinity)
            }
            DCCard {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("试试这些短句").font(DesignTokens.FontToken.cardTitle)
                        Spacer()
                        Text("不用拍照").font(DesignTokens.FontToken.caption).foregroundStyle(DesignTokens.ColorToken.secondary)
                    }
                    Text("没有课本在手边，也可以挑一句读读看。")
                        .font(DesignTokens.FontToken.caption)
                        .foregroundStyle(DesignTokens.ColorToken.secondary)
                    ForEach(session.englishPhrases, id: \.id) { phrase in
                        Button {
                            Task { await session.startEnglishSession(source: "phrase", phraseId: phrase.id) }
                        } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(phrase.text).font(DesignTokens.FontToken.body).foregroundStyle(DesignTokens.ColorToken.ink)
                                Text(phrase.meaning).font(DesignTokens.FontToken.caption).foregroundStyle(DesignTokens.ColorToken.secondary)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(12)
                            .background(DesignTokens.ColorToken.paperSoft)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                    Button("换一批短句") {
                        Task { await session.refreshEnglishPhrases(excluding: session.englishPhrases.map(\.id)) }
                    }
                    .frame(maxWidth: .infinity)
                    Divider()
                    HStack {
                        Text("今日计划 · 英文").foregroundStyle(DesignTokens.ColorToken.mustBlue)
                        Spacer()
                        Text(englishDone ? "已完成" : "还没完成")
                            .foregroundStyle(DesignTokens.ColorToken.secondary)
                    }
                    Text("读完至少一整句并看到反馈，就算完成今天的英文。")
                        .font(DesignTokens.FontToken.caption)
                        .foregroundStyle(DesignTokens.ColorToken.secondary)
                }
            }
            .frame(maxWidth: 420)
        }
        .padding(DesignTokens.Space.landscapeMargin)
        .background(DesignTokens.ColorToken.paper.ignoresSafeArea())
        .navigationTitle("英文跟读")
        .task { await session.refreshEnglishPhrases() }
    }

    private var englishDone: Bool {
        session.home?.plan.resolvedItems.contains(where: { $0.code == "english" && $0.status == "completed" }) == true
    }
}

public struct EnglishPracticeView: View {
    @Bindable var session: AppSession
    let sessionId: String

    public init(session: AppSession, sessionId: String) {
        self.session = session
        self.sessionId = sessionId
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("听示范、跟读").font(DesignTokens.FontToken.planTitle)
            highlightedSentence
            HStack {
                DCButton(session.englishSlow ? "慢速领读中" : "听示范") {
                    session.speakCurrentEnglish(slow: false)
                }
                DCButton("慢速", kind: .secondary) {
                    session.speakCurrentEnglish(slow: true)
                }
            }
            HStack {
                DCButton(session.isRecordingEnglish ? "停止录音" : "我来读", kind: .dad) {
                    Task {
                        if session.isRecordingEnglish {
                            session.stopEnglishRecording()
                            await session.evaluateEnglishAttempt()
                        } else {
                            await session.startEnglishRecording()
                        }
                    }
                }
                DCButton("回听", kind: .secondary) { session.playEnglishRecording() }
                DCButton("重录", kind: .secondary) {
                    session.resetEnglishAttempt()
                    Task { await session.startEnglishRecording() }
                }
            }
            if let guide = session.permissionGuide {
                DCDegradedBanner(guide)
            }
            wordComparison
            if session.englishScore.showsNumericScore, let accuracy = session.englishScore.accuracy {
                Text("朗读内容匹配度 \(accuracy)")
                    .font(DesignTokens.FontToken.cardTitle)
            } else if !session.englishScore.encouragement.isEmpty {
                DCDegradedBanner(session.englishScore.encouragement)
            }
            if let feedback = session.englishFeedback {
                DCCard { Text(feedback) }
            }
            if session.englishAttemptCount >= 3 {
                Text("已经练了三次，可以休息一下，或继续下一句。")
                    .font(DesignTokens.FontToken.caption)
                    .foregroundStyle(DesignTokens.ColorToken.secondary)
            }
            HStack {
                DCButton("下一句", kind: .secondary) {
                    session.englishTargetIndex += 1
                    session.resetEnglishAttempt()
                }
                DCButton("结束") { session.path.removeAll() }
            }
        }
        .padding(DesignTokens.Space.landscapeMargin)
        .background(DesignTokens.ColorToken.paper.ignoresSafeArea())
        .navigationTitle("英文跟读")
        .onDisappear {
            session.speech.stop()
            session.audio.finishTTS()
        }
    }

    private var highlightedSentence: some View {
        let text = session.currentEnglishTarget?.text ?? ""
        return Text(highlighted(text, offset: session.englishSpokenOffset))
            .font(DesignTokens.FontToken.englishLine)
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(DesignTokens.ColorToken.surface)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var wordComparison: some View {
        let pairs = session.englishAlignment?.pairs ?? []
        return FlexibleWordRow(pairs: pairs)
    }

    private func highlighted(_ text: String, offset: Int) -> AttributedString {
        var attributed = AttributedString(text)
        guard offset >= 0, offset < text.utf16.count else { return attributed }
        let start = String.Index(utf16Offset: offset, in: text)
        let ns = (text as NSString)
        let wordRange = ns.rangeOfComposedCharacterSequences(for: NSRange(location: min(offset, ns.length - 1), length: 1))
        if let range = Range(wordRange, in: text),
           let attrRange = Range(range, in: attributed) {
            attributed[attrRange].backgroundColor = DesignTokens.ColorToken.mustFill
            attributed[attrRange].foregroundColor = DesignTokens.ColorToken.mustBlue
        }
        _ = start
        return attributed
    }
}

private struct FlexibleWordRow: View {
    let pairs: [AlignedWord]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("词级对比").font(DesignTokens.FontToken.caption).foregroundStyle(DesignTokens.ColorToken.secondary)
            HStack {
                ForEach(Array(pairs.enumerated()), id: \.offset) { _, pair in
                    if let target = pair.target {
                        Text(target)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 6)
                            .background(color(for: pair))
                            .clipShape(Capsule())
                    }
                }
            }
        }
    }

    private func color(for pair: AlignedWord) -> Color {
        if pair.match { return DesignTokens.ColorToken.choiceFill }
        if pair.recognized == nil { return DesignTokens.ColorToken.amberFill }
        return DesignTokens.ColorToken.challengeFill
    }
}
