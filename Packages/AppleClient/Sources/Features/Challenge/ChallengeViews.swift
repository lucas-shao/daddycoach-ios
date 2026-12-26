import Algorithms
import Domain
import SwiftUI
import Wire

public struct ChallengeView: View {
    @Bindable var session: AppSession
    @State private var answer = ""

    public init(session: AppSession) { self.session = session }

    public var body: some View {
        Group {
            if let list = session.challengeList, list.state != "available" || list.items.isEmpty {
                emptyState(list)
            } else {
                challengeBody
            }
        }
        .padding(DesignTokens.Space.landscapeMargin)
        .background(DesignTokens.ColorToken.paper.ignoresSafeArea())
        .navigationTitle("今日挑战")
        .task { await session.refreshDailyChallenges() }
    }

    private var challengeBody: some View {
        HStack(alignment: .top, spacing: 20) {
            VStack(alignment: .leading, spacing: 16) {
                DCCard(fill: DesignTokens.ColorToken.challengeFill) {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            DCBadge(progressTitle, tone: .challenge)
                            Spacer()
                            Text("自愿参加")
                                .font(DesignTokens.FontToken.caption)
                                .foregroundStyle(DesignTokens.ColorToken.challenge)
                        }
                        Text(session.currentChallenge?.question ?? "正在准备今天的复习题…")
                            .font(DesignTokens.FontToken.mathQuestion)
                        Text("知识点：\((session.currentChallenge?.knowledgeTags ?? []).joined(separator: "、"))")
                            .font(DesignTokens.FontToken.caption)
                            .foregroundStyle(DesignTokens.ColorToken.secondary)
                        Text("这是以前一道题的新样子，答案要你自己算出来。")
                            .font(DesignTokens.FontToken.caption)
                            .foregroundStyle(DesignTokens.ColorToken.secondary)
                    }
                }
                if session.challengeDegraded {
                    DCDegradedBanner(ProductCopy.aiBusy)
                }
                DCCard {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("写下你的答案").font(DesignTokens.FontToken.cardTitle)
                            Spacer()
                            Text("可以先在纸上算").font(DesignTokens.FontToken.caption).foregroundStyle(DesignTokens.ColorToken.secondary)
                        }
                        HStack {
                            TextField("答案", text: $answer)
                                .font(DesignTokens.FontToken.pbNumber)
                                .keyboardType(.decimalPad)
                            Text(session.currentChallenge?.unit ?? "")
                        }
                        .padding()
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(DesignTokens.ColorToken.mustBlue, lineWidth: 2))
                        HStack {
                            DCButton("提交答案") {
                                Task { await session.submitChallengeAnswer(answer) }
                            }
                            DCButton("给我一点提示", kind: .secondary) {
                                Task { await session.requestChallengeHint() }
                            }
                        }
                        if let hint = session.challengeHint {
                            DCDegradedBanner(hint)
                        }
                        if let feedback = session.challengeFeedback {
                            Text(feedback).font(DesignTokens.FontToken.body)
                        }
                    }
                }
            }
            VStack(spacing: 16) {
                numberPad
                DCCard {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("掌握进度").font(DesignTokens.FontToken.cardTitle)
                        Text(ChallengePolicy.masteryCaption(
                            mastery: session.currentChallenge?.mastery,
                            streak: session.currentChallenge?.correctStreak
                        ))
                        .foregroundStyle(DesignTokens.ColorToken.challenge)
                        Text("在不同的日子，自己独立做对两道不同的变种题，就算攻克。")
                            .font(DesignTokens.FontToken.caption)
                            .foregroundStyle(DesignTokens.ColorToken.secondary)
                    }
                }
                DCCard {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("今天先到这里").font(DesignTokens.FontToken.cardTitle)
                        Text("随时可以回来接着做")
                            .font(DesignTokens.FontToken.caption)
                            .foregroundStyle(DesignTokens.ColorToken.secondary)
                        DCButton(LearningCopy.challengeSkip, kind: .secondary) {
                            session.path.removeAll()
                        }
                    }
                }
            }
            .frame(maxWidth: 340)
        }
    }

    private var progressTitle: String {
        let index = session.currentChallenge?.index ?? 1
        let total = session.currentChallenge?.total ?? session.challengeList?.items.count ?? 1
        return "今日挑战 · 第 \(index) 道 / 共 \(total) 道"
    }

    private var numberPad: some View {
        DCCard {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3), spacing: 10) {
                ForEach(["1", "2", "3", "4", "5", "6", "7", "8", "9", ".", "0"], id: \.self) { key in
                    Button(key) { append(key) }
                        .font(.system(size: 24, weight: .semibold))
                        .frame(maxWidth: .infinity, minHeight: 56)
                        .background(DesignTokens.ColorToken.paperSoft)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                Button {
                    if !answer.isEmpty { answer.removeLast() }
                } label: {
                    Image(systemName: "delete.left")
                        .frame(maxWidth: .infinity, minHeight: 56)
                }
            }
        }
    }

    private func emptyState(_ list: DailyChallengeListDTO) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("今日挑战").font(DesignTokens.FontToken.planTitle)
            DCEmptyState(title: ChallengePolicy.emptyCopy(state: list.state), detail: "自愿参加，不影响今天的打卡")
            DCButton("今日练一题", kind: .secondary) {
                Task { await session.startDailyPractice() }
            }
        }
    }

    private func append(_ key: String) {
        if key == ".", answer.contains(".") { return }
        if answer.count < 8 { answer.append(key) }
    }
}
