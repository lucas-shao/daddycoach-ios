import Algorithms
import Domain
import SwiftUI
import UIKit
import Wire

public struct WrongBookView: View {
    @Bindable var session: AppSession
    public init(session: AppSession) { self.session = session }

    public var body: some View {
        HStack(alignment: .top, spacing: 20) {
            sidebar
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text("成长记录")
                        .font(DesignTokens.FontToken.planTitle)
                    Text("数学错题本 · 掌握进度")
                        .font(DesignTokens.FontToken.caption)
                        .foregroundStyle(DesignTokens.ColorToken.secondary)
                    Spacer()
                    Text("最近 30 天")
                        .font(DesignTokens.FontToken.caption)
                        .foregroundStyle(DesignTokens.ColorToken.secondary)
                }
                filterBar
                subjectBar
                if visibleItems.isEmpty {
                    DCEmptyState(title: "还没有待练习的错题", detail: "辅导和变式完成后，需要巩固的题会出现在这里")
                } else {
                    ScrollView {
                        VStack(spacing: 12) {
                            ForEach(visibleItems, id: \.id) { item in
                                mistakeRow(item)
                            }
                            if session.wrongBookFilter != .mastered {
                                masteredFooter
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

    private var visibleItems: [MistakeItemDTO] {
        session.mistakes
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 8) {
            nav("打卡日历", "calendar", .growthCalendar)
            nav("兴趣运动", "clock", .activityHistory)
            nav("个人最佳", "trophy", .personalBest)
            nav("数学错题本", "book", .wrongBook, selected: true)
        }
        .frame(width: 200)
    }

    private var filterBar: some View {
        HStack {
            filterChip("全部", .all)
            filterChip("待巩固", .review)
            filterChip("巩固中", .improving)
            filterChip("已攻克", .mastered)
        }
    }

    private var subjectBar: some View {
        HStack {
            Text("学科").font(DesignTokens.FontToken.caption).foregroundStyle(DesignTokens.ColorToken.secondary)
            Button("数学") {
                session.wrongBookSubject = "math"
                Task { await session.refreshMistakes() }
            }
            .padding(.horizontal, 12)
            .frame(height: 36)
            .background(session.wrongBookSubject == "math" ? DesignTokens.ColorToken.mustFill : DesignTokens.ColorToken.surface)
            .clipShape(Capsule())
            Button("全部学科") {
                session.wrongBookSubject = nil
                Task { await session.refreshMistakes() }
            }
            .padding(.horizontal, 12)
            .frame(height: 36)
            .background(session.wrongBookSubject == nil ? DesignTokens.ColorToken.mustFill : DesignTokens.ColorToken.surface)
            .clipShape(Capsule())
        }
    }

    private func mistakeRow(_ item: MistakeItemDTO) -> some View {
        DCCard {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(item.summary).font(DesignTokens.FontToken.body)
                    Text("知识点：\(item.tags.joined(separator: " · ")) · 记录于 \(item.archivedDate.iso)")
                        .font(DesignTokens.FontToken.caption)
                        .foregroundStyle(DesignTokens.ColorToken.secondary)
                    Text(progressCaption(item))
                        .font(DesignTokens.FontToken.caption)
                        .foregroundStyle(DesignTokens.ColorToken.secondary)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 8) {
                    DCBadge(MasteryStatus(rawValue: item.mastery)?.label ?? item.mastery, tone: tone(for: item.mastery))
                    DCButton("再练一次", kind: .secondary) {
                        session.navigate(.wrongBookDetail(id: item.id))
                    }
                    .frame(width: 120)
                }
            }
        }
        .onTapGesture {
            session.navigate(.wrongBookDetail(id: item.id))
        }
    }

    private var masteredFooter: some View {
        DCCard(fill: DesignTokens.ColorToken.choiceFill) {
            HStack {
                DCBadge("已攻克 \(session.mistakes.filter { $0.mastery == "mastered" }.count) 道", tone: .choice)
                Text("在「已攻克」里可以随时回看，想再练也可以。")
                    .font(DesignTokens.FontToken.caption)
                    .foregroundStyle(DesignTokens.ColorToken.secondary)
            }
        }
    }

    private func filterChip(_ title: String, _ filter: WrongBookFilter) -> some View {
        Button(title) {
            Task { await session.refreshMistakes(filter: filter) }
        }
        .padding(.horizontal, 14)
        .frame(height: 40)
        .background(session.wrongBookFilter == filter ? DesignTokens.ColorToken.mustFill : DesignTokens.ColorToken.surface)
        .clipShape(Capsule())
    }

    private func nav(_ title: String, _ icon: String, _ route: AppRoute, selected: Bool = false) -> some View {
        Button {
            session.navigate(route)
        } label: {
            Label(title, systemImage: icon)
                .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
                .padding(.horizontal, 12)
                .background(selected ? DesignTokens.ColorToken.surface : Color.clear)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private func progressCaption(_ item: MistakeItemDTO) -> String {
        if item.mastery == "improving" {
            return "不同日子独立答对 \(item.correctStreak)/2"
        }
        if item.mastery == "review" || item.mastery == "pending" {
            return item.correctStreak == 0 ? "还没有独立答对" : "辅导后还没独立验证"
        }
        return WrongBookPolicy.progressLabel(mastery: item.mastery, streak: item.correctStreak)
    }

    private func tone(for mastery: String) -> DCBadge.Tone {
        switch mastery {
        case "improving": return .must
        case "review", "pending": return .amber
        case "mastered": return .choice
        default: return .amber
        }
    }
}

public struct WrongBookDetailView: View {
    @Bindable var session: AppSession
    let mistakeId: String

    public init(session: AppSession, mistakeId: String) {
        self.session = session
        self.mistakeId = mistakeId
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(session.mistakeDetail?.summary ?? "错题详情")
                    .font(DesignTokens.FontToken.planTitle)
                if let data = session.mistakeImageData, let image = UIImage(data: data) {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .frame(maxHeight: 280)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                } else {
                    DCDegradedBanner("原题图会在授权后通过播放接口展示。没有图片时仍可看文字摘要。")
                }
                if let detail = session.mistakeDetail {
                    Text("知识点：\(detail.tags.joined(separator: " · "))")
                    Text(WrongBookPolicy.progressLabel(mastery: detail.mastery, streak: detail.correctStreak))
                    if let solution = detail.unlockedSolution {
                        DCCard {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("已解锁讲解").font(DesignTokens.FontToken.cardTitle)
                                Text(solution.problemRestate)
                                ForEach(Array(solution.steps.enumerated()), id: \.offset) { _, step in
                                    Text("\(step.expression) · \(step.reason)")
                                }
                            }
                        }
                    } else {
                        Text("完整讲解会在解锁后显示，这里只看已开放的内容。")
                            .foregroundStyle(DesignTokens.ColorToken.secondary)
                    }
                    if let first = detail.firstAttempt {
                        Text("首次作答：\(first.answer ?? "—") · \(first.verdict ?? "")")
                    }
                    ForEach(detail.laterAttempts ?? [], id: \.id) { attempt in
                        Text("后续尝试：\(attempt.answer ?? "—") · \(attempt.submittedAt ?? "")")
                            .font(DesignTokens.FontToken.caption)
                    }
                    ForEach(detail.tutoringNotes ?? [], id: \.self) { note in
                        Text(note).font(DesignTokens.FontToken.caption)
                    }
                    if WrongBookPolicy.canDisplayMastered(serverMastery: detail.mastery) {
                        DCBadge("已攻克", tone: .choice)
                    }
                }
                HStack {
                    DCButton("再练一次") {
                        Task { await session.practiceMistake(id: mistakeId) }
                    }
                    DCButton("变式巩固", kind: .secondary) {
                        Task { await session.practiceMistake(id: mistakeId) }
                    }
                }
            }
        }
        .padding(DesignTokens.Space.landscapeMargin)
        .background(DesignTokens.ColorToken.paper.ignoresSafeArea())
        .task { await session.loadMistakeDetail(id: mistakeId) }
        .navigationTitle("错题详情")
    }
}
