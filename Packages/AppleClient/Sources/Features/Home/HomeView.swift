import Algorithms
import Domain
import SwiftUI
import UIKit
import Wire

public struct HomeView: View {
    @Bindable var session: AppSession

    public init(session: AppSession) {
        self.session = session
    }

    public var body: some View {
        GeometryReader { proxy in
            let wide = proxy.size.width >= 900
            ScrollView {
                VStack(alignment: .leading, spacing: DesignTokens.Space.columnGap) {
                    header
                    if let banner = session.banner {
                        DCDegradedBanner(banner)
                    }
                    if session.pendingOutboxCount > 0 {
                        DCDegradedBanner("\(ProductCopy.waitingSync) · \(session.pendingOutboxCount) 条")
                    }
                    if wide {
                        HStack(alignment: .top, spacing: DesignTokens.Space.columnGap) {
                            greetingColumn
                            if session.home?.dadNote != nil {
                                noteColumn
                            }
                        }
                        HStack(alignment: .top, spacing: DesignTokens.Space.columnGap) {
                            planCard
                            VStack(spacing: 16) {
                                challengeCard
                                incompleteCard
                            }
                            .frame(maxWidth: 360)
                        }
                    } else {
                        greetingColumn
                        if session.home?.dadNote != nil { noteColumn }
                        planCard
                        challengeCard
                        incompleteCard
                    }
                }
                .padding(.horizontal, wide ? DesignTokens.Space.landscapeMargin : 20)
                .padding(.top, 16)
                .padding(.bottom, 120)
            }
            .safeAreaInset(edge: .bottom) { bottomBar }
        }
        .background(DesignTokens.ColorToken.paper.ignoresSafeArea())
        .navigationBarHidden(true)
        .refreshable {
            await session.refreshHome()
        }
        .task {
            await session.refreshHome()
            await session.loadDadAvatarImage()
        }
    }

    private var header: some View {
        HStack {
            Image(systemName: "sun.max.fill").foregroundStyle(DesignTokens.ColorToken.honey)
            Text("今天")
                .font(DesignTokens.FontToken.homeTitle)
                .foregroundStyle(DesignTokens.ColorToken.ink)
            Text(dateLabel)
                .font(DesignTokens.FontToken.caption)
                .foregroundStyle(DesignTokens.ColorToken.secondary)
            Spacer()
            headerLink("我的周计划", icon: "calendar") { session.navigate(.weeklyPlan) }
            headerLink("成长记录", icon: "leaf") { session.navigate(.growthCalendar) }
            headerLink("设置", icon: "gearshape") { session.navigate(.settings) }
        }
    }

    private var greetingColumn: some View {
        HStack(alignment: .top, spacing: 16) {
            avatar
            VStack(alignment: .leading, spacing: 8) {
                Text(greetingTitle)
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(DesignTokens.ColorToken.bubbleInk)
                if let quote = session.home?.greeting.quoteText {
                    Text("“\(quote)”")
                        .font(DesignTokens.FontToken.caption)
                        .foregroundStyle(DesignTokens.ColorToken.secondary)
                }
                if let twist = session.home?.greeting.funnyTwist {
                    Label(twist, systemImage: "face.smiling")
                        .font(DesignTokens.FontToken.caption)
                        .foregroundStyle(DesignTokens.ColorToken.bubbleInk)
                }
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(DesignTokens.ColorToken.greeting)
            .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.card, style: .continuous))
        }
    }

    private var noteColumn: some View {
        Group {
            if let note = session.home?.dadNote {
                DadNoteCard(
                    content: note.content,
                    hasAudio: note.hasAudio,
                    durationSec: note.durationSec,
                    unread: note.readAt == nil,
                    transcriptAvailable: note.transcriptAvailable,
                    transcript: note.transcript,
                    isPlaying: session.playback.isPlaying && session.playback.mediaId == note.audioMediaId,
                    progress: session.playback.duration == 0 ? 0 : session.playback.current / session.playback.duration,
                    onPlay: { Task { await session.playDadNote() } }
                )
            }
        }
    }

    private var planCard: some View {
        DCCard {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    if showsRing {
                        DCProgressRing(
                            completed: session.home?.checkIn.completedCount ?? 0,
                            planned: session.home?.checkIn.plannedCount ?? 0
                        )
                    }
                    Text("今日计划")
                        .font(DesignTokens.FontToken.cardTitle)
                    Spacer()
                    if let streak = session.home?.checkIn.streakDays {
                        DCBadge("连续打卡 \(streak) 天", tone: .amber)
                    }
                }
                if session.home?.plan.state == "rest" {
                    DCEmptyState(title: ProductCopy.restDay, detail: "今天可以好好放松")
                } else if session.home?.plan.state == "unplanned" || session.home == nil {
                    DCEmptyState(title: ProductCopy.unplanned, detail: "先去安排这一周吧")
                    DCButton("去安排周计划", kind: .secondary) { session.navigate(.weeklyPlan) }
                } else {
                    DCBadge("必打卡", tone: .must)
                    ForEach(session.home?.plan.mandatory ?? [], id: \.planItemId) { item in
                        planRow(item, choice: false)
                    }
                    DCBadge("今日选择", tone: .choice)
                    ForEach(session.home?.plan.optional ?? [], id: \.planItemId) { item in
                        planRow(item, choice: true)
                    }
                    swapRow
                }
            }
        }
    }

    private var swapRow: some View {
        Group {
            if session.explainedSuccessVisible || session.home?.plan.optional.contains(where: \.explained) == true {
                Text("舞蹈已经说明原因，今天不再换")
                    .font(DesignTokens.FontToken.caption)
                    .foregroundStyle(DesignTokens.ColorToken.secondary)
                    .opacity(session.home?.plan.optional.contains(where: \.explained) == true ? 1 : 0)
            } else if session.optionalAssignment?.swapUsed == true || session.home?.optionalAssignment?.swapUsed == true {
                HStack {
                    Text(ProductCopy.swapUsed)
                    Spacer()
                    if let note = session.lastSwapNote {
                        Text(note)
                    }
                }
                .font(DesignTokens.FontToken.caption)
                .foregroundStyle(DesignTokens.ColorToken.secondary)
            } else if canShowSwap {
                Button("换一换 · 今天还可以换 1 次") {
                    Task { await session.swapOptional() }
                }
                .font(DesignTokens.FontToken.caption)
                .foregroundStyle(DesignTokens.ColorToken.choiceStrong)
                .dcMinTouch()
            }
        }
    }

    private var canShowSwap: Bool {
        guard let item = session.home?.plan.optional.first else { return false }
        if item.status == "completed" || item.explained { return false }
        if session.optionalAssignment?.assignedItems.first?.started == true { return false }
        return true
    }

    private var challengeCard: some View {
        DCCard(fill: DesignTokens.ColorToken.challengeFill) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Label("今日挑战", systemImage: "flag.fill")
                        .foregroundStyle(DesignTokens.ColorToken.challenge)
                    Spacer()
                    Text("自愿参加").font(DesignTokens.FontToken.caption).foregroundStyle(DesignTokens.ColorToken.secondary)
                }
                Text("这道题，今天换个样子再试试")
                    .font(DesignTokens.FontToken.body)
                if let challenge = session.home?.challenge {
                    Text("巩固中  \(challenge.completed)/\(max(challenge.total, 1))")
                        .font(DesignTokens.FontToken.caption)
                        .foregroundStyle(DesignTokens.ColorToken.secondary)
                }
                DCButton("想挑战就试试", kind: .secondary) { session.navigate(.dailyChallenge) }
            }
        }
    }

    private var incompleteCard: some View {
        Group {
            if session.explainedSuccessVisible {
                DCCard(fill: DesignTokens.ColorToken.noteFill) {
                    HStack(alignment: .top, spacing: 12) {
                        defaultAvatar.frame(width: 48, height: 48)
                        VStack(alignment: .leading, spacing: 8) {
                            Text(ProductCopy.incompleteReasonSuccess)
                                .font(DesignTokens.FontToken.body)
                            Text(session.explainedItemsLabel)
                                .font(DesignTokens.FontToken.caption)
                                .foregroundStyle(DesignTokens.ColorToken.secondary)
                            HStack {
                                Button("修改") { session.overlay = .incompleteReason(.allRemaining) }
                                Button("撤回") { Task { await session.withdrawIncompleteReason() } }
                            }
                        }
                    }
                }
            } else if session.shouldShowIncompleteReasonEntry {
                Button {
                    session.overlay = .incompleteReason(.allRemaining)
                } label: {
                    HStack {
                        Image(systemName: "mic.fill").foregroundStyle(DesignTokens.ColorToken.dad)
                        Text("今天完不成？语音告诉爸爸")
                            .foregroundStyle(DesignTokens.ColorToken.ink)
                        Spacer()
                        Image(systemName: "chevron.right")
                    }
                    .padding(18)
                    .background(DesignTokens.ColorToken.surface)
                    .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.card, style: .continuous))
                }
                .buttonStyle(.plain)
                .dcMinTouch()
                .accessibilityIdentifier("home.incompleteReason")
            }
        }
    }

    private var bottomBar: some View {
        HStack(spacing: 12) {
            bottomItem("数学教练", "function", "拍题圈题") { session.navigate(.mathEntry) }
            bottomItem("英文跟读", "textformat.abc", "拍课本跟读") { session.navigate(.englishEntry) }
            bottomItem("记一下", "square.and.pencil", "兴趣与运动") { session.navigate(.recordPicker) }
            bottomItem("成长记录", "leaf", "我的个人最佳") { session.navigate(.growthCalendar) }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
        .background(.ultraThinMaterial)
    }

    private func planRow(_ item: HomePlanItemDTO, choice: Bool) -> some View {
        Button {
            if item.code == "english" {
                session.navigate(.englishEntry)
            } else if item.code == "math" {
                session.navigate(.mathEntry)
            } else {
                if choice {
                    Task { await session.startOptionalIfNeeded(planItemId: item.planItemId) }
                }
                session.navigate(.recordActivity(activityTypeId: item.activityTypeId, planItemId: item.planItemId, source: choice ? .optional : .plan))
            }
        } label: {
            HStack {
                Image(systemName: item.status == "completed" ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(item.status == "completed" ? DesignTokens.ColorToken.mustBlue : DesignTokens.ColorToken.secondary)
                VStack(alignment: .leading, spacing: 4) {
                    Text(item.name).font(DesignTokens.FontToken.body).foregroundStyle(DesignTokens.ColorToken.ink)
                    if choice {
                        Text("从你的选择池抽到")
                            .font(DesignTokens.FontToken.caption)
                            .foregroundStyle(DesignTokens.ColorToken.secondary)
                    }
                }
                if item.explained {
                    DCBadge(item.completedLater ? "后来完成了" : "已说明原因", tone: .amber)
                }
                Spacer()
                if item.status != "completed" && !item.explained {
                    Text(actionTitle(item))
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14)
                        .frame(height: 40)
                        .background(choice ? DesignTokens.ColorToken.choice : DesignTokens.ColorToken.mustBlue)
                        .clipShape(Capsule())
                } else if item.status == "completed" {
                    Text("已完成").foregroundStyle(DesignTokens.ColorToken.secondary)
                }
            }
            .padding(12)
            .background(choice ? DesignTokens.ColorToken.choiceFill : DesignTokens.ColorToken.mustFill)
            .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.control, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: DesignTokens.Radius.control)
                    .stroke(session.highlightPending && item.status != "completed" ? DesignTokens.ColorToken.honey : .clear, lineWidth: 2)
            )
        }
        .buttonStyle(.plain)
        .dcMinTouch()
    }

    private func actionTitle(_ item: HomePlanItemDTO) -> String {
        if item.code == "english" { return "开始跟读" }
        if item.code == "math" { return "开始" }
        return "开始"
    }

    private var avatar: some View {
        Circle()
            .fill(DesignTokens.ColorToken.noteFill)
            .frame(width: 72, height: 72)
            .overlay {
                if let image = session.dadAvatarImage {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                } else {
                    defaultAvatarIcon
                }
            }
            .clipShape(Circle())
            .accessibilityLabel("爸爸头像")
    }

    private var defaultAvatar: some View {
        Circle()
            .fill(DesignTokens.ColorToken.noteFill)
            .overlay(defaultAvatarIcon)
            .accessibilityLabel("爸爸头像")
    }

    private var defaultAvatarIcon: some View {
        Image(systemName: "person.crop.circle.fill")
            .resizable()
            .scaledToFit()
            .padding(8)
            .foregroundStyle(DesignTokens.ColorToken.dad)
    }

    private var greetingTitle: String {
        if let text = session.home?.greeting.greetingText, !text.isEmpty { return text }
        if session.nickname.isEmpty { return "今天也按自己的节奏来吧" }
        return "\(session.nickname)，今天也加油"
    }

    private var dateLabel: String {
        let date = session.home?.businessDate ?? BusinessCalendar.businessDate(from: Date())
        return "\(date.month) 月 \(date.day) 日  \(BusinessCalendar.weekdayLabel(date))"
    }

    private var showsRing: Bool {
        guard let state = session.home?.plan.state else { return false }
        return state == "planned"
    }

    private func headerLink(_ title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: icon)
                .font(DesignTokens.FontToken.caption)
                .foregroundStyle(DesignTokens.ColorToken.ink)
                .dcMinTouch()
        }
        .buttonStyle(.plain)
    }

    private func bottomItem(_ title: String, _ icon: String, _ subtitle: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Image(systemName: icon)
                    .foregroundStyle(DesignTokens.ColorToken.mustBlue)
                VStack(alignment: .leading) {
                    Text(title).font(.system(size: 16, weight: .semibold)).foregroundStyle(DesignTokens.ColorToken.ink)
                    Text(subtitle).font(.system(size: 12)).foregroundStyle(DesignTokens.ColorToken.secondary)
                }
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(DesignTokens.ColorToken.secondary)
            }
            .padding(12)
            .background(DesignTokens.ColorToken.surface)
            .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.control, style: .continuous))
        }
        .buttonStyle(.plain)
        .dcMinTouch()
    }
}
