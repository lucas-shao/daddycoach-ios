import SwiftUI
import Wire

public struct WrongBookView: View {
    @Bindable var session: AppSession
    public init(session: AppSession) { self.session = session }

    public var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("数学错题本 · 掌握进度")
                .font(DesignTokens.FontToken.planTitle)
            if session.mistakes.isEmpty {
                DCEmptyState(title: "还没有待练习的错题", detail: "辅导和变式完成后，需要巩固的题会出现在这里")
            } else {
                ForEach(session.mistakes, id: \.id) { item in
                    DCCard {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(item.summary).font(DesignTokens.FontToken.body)
                            Text(item.tags.joined(separator: " · "))
                                .font(DesignTokens.FontToken.caption)
                                .foregroundStyle(DesignTokens.ColorToken.secondary)
                            Text("掌握：\(item.mastery) · 连续独立答对 \(item.correctStreak)")
                                .font(DesignTokens.FontToken.caption)
                            DCButton("再练一次", kind: .secondary) {
                                session.navigate(.mathPractice(variantId: item.id, challengeId: nil))
                            }
                        }
                    }
                }
            }
        }
        .padding(DesignTokens.Space.landscapeMargin)
        .background(DesignTokens.ColorToken.paper.ignoresSafeArea())
        .task { await session.refreshMistakes() }
        .navigationTitle("数学错题本")
    }
}
