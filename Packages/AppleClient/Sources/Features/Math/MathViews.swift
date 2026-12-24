import Algorithms
import Domain
import SwiftUI
import Wire

public struct MathEntryView: View {
    @Bindable var session: AppSession
    @State private var manualText = ""
    @State private var showManual = false

    public init(session: AppSession) { self.session = session }

    public var body: some View {
        HStack(alignment: .top, spacing: 20) {
            DCCard {
                VStack(alignment: .leading, spacing: 16) {
                    Image(systemName: "camera.fill")
                        .font(.system(size: 36))
                        .foregroundStyle(.white)
                        .frame(width: 72, height: 72)
                        .background(DesignTokens.ColorToken.mustBlue)
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    Text("遇到不会的题？拍下来圈一圈")
                        .font(DesignTokens.FontToken.cardTitle)
                    Text("拍一道完整的题，用手指把不会的地方圈起来，我们一步一步想。")
                        .foregroundStyle(DesignTokens.ColorToken.secondary)
                    HStack {
                        DCButton("拍一道题") { session.navigate(.capture(subject: .math)) }
                        DCButton("从相册选", kind: .secondary) { session.navigate(.capture(subject: .math)) }
                    }
                    Text("① 拍照  →  ② 画个圈  →  ③ 确认题目  →  ④ 一起想一想")
                        .font(DesignTokens.FontToken.caption)
                        .foregroundStyle(DesignTokens.ColorToken.secondary)
                    Button("其他方式：手动输入题目") { showManual = true }
                    if showManual {
                        TextField("把题目写在这里", text: $manualText)
                            .textFieldStyle(.roundedBorder)
                        DCButton("开始想这道题") {
                            session.recognizedText = manualText
                            session.recognitionId = nil
                            Task { await session.confirmRecognizedQuestion() }
                        }
                    }
                }
            }
            VStack(spacing: 16) {
                DCCard {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("继续上次").font(DesignTokens.FontToken.cardTitle)
                        Text(session.home?.resume?.mathSessionId == nil ? "没有未完成的辅导" : "停在辅导进行中")
                            .foregroundStyle(DesignTokens.ColorToken.secondary)
                        HStack {
                            DCButton("继续上次") { Task { await session.resumeMathSession() } }
                            DCButton("重新开始", kind: .secondary) { session.navigate(.capture(subject: .math)) }
                        }
                    }
                }
                DCCard {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("今日练一题").font(DesignTokens.FontToken.cardTitle)
                        Text("没有作业难题时，也可以做一道适合你的小题。")
                            .font(DesignTokens.FontToken.caption)
                        DCButton("来一道", kind: .secondary) { Task { await session.startDailyPractice() } }
                    }
                }
                DCCard(fill: DesignTokens.ColorToken.challengeFill) {
                    HStack {
                        Text("今日挑战")
                        Spacer()
                        Button("去看看") { session.navigate(.dailyChallenge) }
                    }
                }
                DCCard {
                    Button {
                        session.navigate(.wrongBook)
                    } label: {
                        HStack {
                            VStack(alignment: .leading) {
                                Text("数学错题本")
                                Text("还有 \(session.mistakes.count) 道在练习中")
                                    .font(DesignTokens.FontToken.caption)
                                    .foregroundStyle(DesignTokens.ColorToken.secondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .frame(maxWidth: 380)
        }
        .padding(DesignTokens.Space.landscapeMargin)
        .background(DesignTokens.ColorToken.paper.ignoresSafeArea())
        .navigationTitle("数学教练")
        .task { await session.refreshMistakes() }
    }
}

public struct MathTutorView: View {
    @Bindable var session: AppSession
    let sessionId: String
    @State private var askText = ""
    @State private var voiceListening = false

    public init(session: AppSession, sessionId: String) {
        self.session = session
        self.sessionId = sessionId
    }

    public var body: some View {
        HStack(alignment: .top, spacing: 20) {
            DCCard {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("把不会的地方圈起来").font(DesignTokens.FontToken.cardTitle)
                        Spacer()
                        DCBadge("已圈好 1 题", tone: .choice)
                    }
                    if let image = session.captureImage {
                        Image(uiImage: image).resizable().scaledToFit().frame(maxHeight: 420)
                    } else {
                        Text(session.mathState.questionText)
                            .font(DesignTokens.FontToken.body)
                    }
                    HStack {
                        Button("重拍") { session.navigate(.capture(subject: .math)) }
                        Button("重画 / 调整圈选") { session.navigate(.capture(subject: .math)) }
                        Spacer()
                        DCButton("认一认", kind: .secondary) { session.requestMathSwitch() }
                            .frame(width: 140)
                    }
                }
            }
            DCCard {
                VStack(alignment: .leading, spacing: 12) {
                    stepHeader
                    if session.mathState.isDegraded {
                        DCDegradedBanner(session.mathState.degradedMessage ?? ProductCopy.aiBusy)
                        Text("可以先写下你的想法，或请爸爸帮忙。进度还在，不会卡住。")
                        DCButton("再试一次", kind: .secondary) {
                            session.mathState = MathTutorStateMachine.reduce(state: session.mathState, event: .retryFromDegraded)
                        }
                    }
                    Text(session.mathState.turnQuestion.isEmpty ? "我们一步一步想。" : session.mathState.turnQuestion)
                        .font(DesignTokens.FontToken.mathQuestion)
                    ForEach(session.mathState.options, id: \.id) { option in
                        Button {
                            session.mathState.selectedOptionId = option.id
                        } label: {
                            HStack {
                                Text("\(option.id)  \(option.text)")
                                Spacer()
                                if session.mathState.selectedOptionId == option.id {
                                    Image(systemName: "checkmark")
                                }
                            }
                            .padding()
                            .background(session.mathState.selectedOptionId == option.id ? DesignTokens.ColorToken.mustFill : DesignTokens.ColorToken.surface)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                    DCButton("我懂了，下一步") {
                        Task {
                            if let option = session.mathState.selectedOptionId {
                                await session.submitMathTurn(action: .answer, text: nil, optionId: option, source: .choice)
                            } else if !askText.isEmpty {
                                await session.submitMathTurn(action: .answer, text: askText, optionId: nil, source: .text)
                            } else {
                                await session.submitMathTurn(action: .hint, text: nil, optionId: nil, source: .text)
                            }
                        }
                    }
                    HStack {
                        DCButton("给我一点提示", kind: .secondary) {
                            Task { await session.submitMathTurn(action: .hint, text: nil, optionId: nil, source: .text) }
                        }
                        DCButton(voiceListening ? "停止识别" : "语音问问", kind: .secondary) {
                            Task { await toggleVoice() }
                        }
                    }
                    if session.mathState.awaitingVoiceConfirm {
                        Text("请确认要问的话，可以改一改。原声不会上传。")
                            .font(DesignTokens.FontToken.caption)
                        TextField("确认后的问题", text: $session.mathState.voiceDraft)
                            .textFieldStyle(.roundedBorder)
                        DCButton("确认后按文本提交") {
                            Task { await session.confirmVoiceAskAndSend() }
                        }
                        Button("取消") {
                            session.mathState = MathTutorStateMachine.reduce(state: session.mathState, event: .cancelVoiceAsk)
                        }
                    } else {
                        TextField("写下你的想法，或先语音问问", text: $askText)
                            .textFieldStyle(.roundedBorder)
                    }
                    if let feedback = session.mathState.lastFeedback {
                        Text(feedback).foregroundStyle(DesignTokens.ColorToken.secondary)
                    }
                    HStack {
                        Button("生成一道类似变种题") { Task { await session.loadVariants() } }
                        Spacer()
                        Button("完成后解锁") {
                            session.mathState = MathTutorStateMachine.reduce(state: session.mathState, event: .finish)
                        }
                    }
                    .font(DesignTokens.FontToken.caption)
                }
            }
        }
        .padding(DesignTokens.Space.landscapeMargin)
        .background(DesignTokens.ColorToken.paper.ignoresSafeArea())
        .navigationTitle("拍照圈题")
        .task {
            if session.mathState.sessionId != sessionId, sessionId != "manual", sessionId != "new", sessionId != "resume" {
                await session.loadMathSession(id: sessionId)
            }
        }
        .safeAreaInset(edge: .bottom) {
            if let guide = session.permissionGuide {
                DCDegradedBanner(guide).padding()
            }
        }
    }

    private var stepHeader: some View {
        HStack {
            Label("想一想", systemImage: session.mathState.stepIndex > 1 ? "checkmark.circle.fill" : "1.circle")
            Text("试一试")
                .foregroundStyle(session.mathState.stepIndex >= 2 ? DesignTokens.ColorToken.mustBlue : DesignTokens.ColorToken.secondary)
            Text("看拆解")
                .foregroundStyle(session.mathState.solutionUnlocked ? DesignTokens.ColorToken.mustBlue : DesignTokens.ColorToken.secondary)
        }
        .font(DesignTokens.FontToken.caption)
    }

    private func toggleVoice() async {
        if voiceListening {
            session.stopVoiceAsk()
            voiceListening = false
        } else {
            await session.startVoiceAsk()
            voiceListening = session.permissionGuide == nil
        }
    }
}

public struct MathPracticeView: View {
    @Bindable var session: AppSession
    let variantId: String
    let challengeId: String?
    @State private var answer = ""
    @State private var hintUsed = false

    public init(session: AppSession, variantId: String, challengeId: String?) {
        self.session = session
        self.variantId = variantId
        self.challengeId = challengeId
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("即时变式题").font(DesignTokens.FontToken.planTitle)
            if session.mathState.isDegraded {
                DCDegradedBanner(ProductCopy.aiBusy)
            }
            Text(session.variantQuestion?.question ?? "正在准备题目…")
                .font(DesignTokens.FontToken.mathQuestion)
            TextField("写下你的答案", text: $answer)
                .textFieldStyle(.roundedBorder)
            HStack {
                DCButton("提交答案") {
                    Task { await session.submitVariant(answer: answer, hintUsed: hintUsed, challengeId: challengeId) }
                }
                DCButton("给我一点提示", kind: .secondary) {
                    hintUsed = true
                    Task {
                        _ = try? await session.authorizedClient().send(Endpoints.variantHint(id: variantId), idempotencyKey: UUID().uuidString)
                    }
                }
            }
            if let feedback = session.variantFeedback {
                DCCard { Text(feedback) }
            }
            Button("查看错题本") { session.navigate(.wrongBook) }
        }
        .padding(DesignTokens.Space.landscapeMargin)
        .background(DesignTokens.ColorToken.paper.ignoresSafeArea())
    }
}
