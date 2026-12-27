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
            let margin: CGFloat = wide ? 44 : 32
            let gap: CGFloat = 24
            let available = max(proxy.size.width - margin * 2, 0)
            let leftWidth = wide ? (available - gap) * 568 / 1328 : available
            VStack(alignment: .leading, spacing: 12) {
                header
                if let banner = session.banner {
                    DCDegradedBanner(banner)
                }
                if session.pendingOutboxCount > 0 {
                    Button {
                        session.navigate(.pendingSync)
                    } label: {
                        DCDegradedBanner("\(ProductCopy.waitingSync) · \(session.pendingOutboxCount) 条 · \(ProductCopy.pendingSyncReview)")
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("home.pendingSync")
                }
                if session.home == nil, session.banner != nil {
                    DCButton("再试一次", kind: .secondary) {
                        Task { await session.refreshHome() }
                    }
                    .frame(width: 160)
                }
                if wide {
                    HStack(alignment: .top, spacing: gap) {
                        leftColumn
                            .frame(width: leftWidth)
                            .frame(maxHeight: .infinity)
                        todayMasterCard(scrollInternally: true)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                    .frame(maxHeight: .infinity)
                } else {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 16) {
                            companionCard(sideBySide: proxy.size.width >= 700)
                            weekPersistCard
                            todayMasterCard(scrollInternally: false)
                        }
                        .padding(.bottom, 32)
                    }
                }
            }
            .padding(.horizontal, margin)
            .padding(.top, 12)
            .padding(.bottom, 12)
        }
        .background(DesignTokens.ColorToken.paper.ignoresSafeArea())
        .navigationBarHidden(true)
        .refreshable {
            await session.refreshHome()
            session.refreshPlanCompletePrompt()
        }
        .task {
            await session.refreshHome()
            await session.refreshTodayActivityRecords()
            await session.refreshWeekCheckIns()
            session.refreshPlanCompletePrompt()
            await session.loadDadAvatarImage()
        }
        .onDisappear {
            session.acknowledgePlanCompletePromptIfNeeded()
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: "sun.max.fill")
                .font(.system(size: 28))
                .foregroundStyle(DesignTokens.ColorToken.honey)
            Text("今天")
                .font(.system(size: 36, weight: .bold))
                .foregroundStyle(DesignTokens.ColorToken.ink)
            Text(dateLabel)
                .font(.system(size: 22, weight: .medium))
                .foregroundStyle(DesignTokens.ColorToken.secondary)
            Spacer()
            Button {
                session.navigate(.weeklyPlan)
            } label: {
                Label("我的周计划", systemImage: "calendar")
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundStyle(DesignTokens.ColorToken.ink)
                    .padding(.horizontal, 18)
                    .frame(height: 52)
                    .background(DesignTokens.ColorToken.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(DesignTokens.ColorToken.stroke, lineWidth: 1)
                    )
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("home.weeklyPlan")
            .accessibilityLabel("我的周计划")
            Button {
                session.openGrowthCalendar()
            } label: {
                Label("成长记录", systemImage: "chart.bar")
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundStyle(Color(red: 70 / 255, green: 82 / 255, blue: 104 / 255))
                    .padding(.horizontal, 12)
                    .frame(height: 52)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("home.growth")
            .accessibilityLabel("成长记录")
        }
    }

    private var leftColumn: some View {
        GeometryReader { geo in
            let weekMinHeight: CGFloat = 156
            let stackSpacing: CGFloat = 20
            let companionMinHeight = max(geo.size.height - weekMinHeight - stackSpacing, 0)
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: stackSpacing) {
                    companionCard(sideBySide: false)
                        .frame(minHeight: companionMinHeight, alignment: .top)
                    weekPersistCard
                        .frame(minHeight: weekMinHeight)
                }
                .frame(maxWidth: .infinity, minHeight: geo.size.height, alignment: .top)
            }
            .scrollBounceBehavior(.basedOnSize)
            .accessibilityIdentifier("home.leftColumn")
        }
    }

    private func companionCard(sideBySide: Bool) -> some View {
        DCCard {
            VStack(alignment: .leading, spacing: 30) {
                greetingRow
                if sideBySide, HomeV6Policy.latestDadTextNote(session.home) != nil {
                    HStack(alignment: .top, spacing: 16) {
                        quoteBlock
                        dadMessageBlock
                    }
                } else {
                    quoteBlock
                    dadMessageBlock
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("home.companion")
    }

    private var greetingRow: some View {
        HStack(alignment: .center, spacing: 20) {
            avatar
            VStack(alignment: .leading, spacing: 4) {
                Text(HomeV6Policy.greetingLabel)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Color(red: 73 / 255, green: 106 / 255, blue: 147 / 255))
                Text(greetingTitle)
                    .font(.system(size: 25, weight: .bold))
                    .foregroundStyle(DesignTokens.ColorToken.bubbleInk)
                    .lineLimit(nil)
                    .fixedSize(horizontal: false, vertical: true)
                    .multilineTextAlignment(.leading)
            }
            .padding(.horizontal, 21)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(DesignTokens.ColorToken.greeting)
            .clipShape(RoundedRectangle(cornerRadius: 21, style: .continuous))
        }
    }

    private var quoteBlock: some View {
        VStack(alignment: .leading, spacing: 9) {
            Label(HomeV6Policy.quoteTitle, systemImage: "book")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(DesignTokens.ColorToken.quoteInk)
                .accessibilityIdentifier("home.dailyPoem.title")
            if let quote = HomeV6Policy.trimmedQuoteField(session.home?.greeting.quoteText) {
                Text("“\(quote)”")
                    .font(.system(size: 27, weight: .semibold))
                    .foregroundStyle(DesignTokens.ColorToken.ink)
                    .lineLimit(nil)
                    .fixedSize(horizontal: false, vertical: true)
                    .multilineTextAlignment(.leading)
                    .accessibilityIdentifier("home.dailyPoem.quote")
            }
            if let author = HomeV6Policy.trimmedQuoteField(session.home?.greeting.quoteAuthor) {
                Text(author)
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(DesignTokens.ColorToken.quoteInk)
                    .lineLimit(nil)
                    .fixedSize(horizontal: false, vertical: true)
                    .multilineTextAlignment(.leading)
                    .accessibilityIdentifier("home.dailyPoem.author")
            }
            if let tip = HomeV6Policy.trimmedQuoteField(session.home?.greeting.funnyTwist) {
                Text(tip)
                    .font(.system(size: 18))
                    .foregroundStyle(DesignTokens.ColorToken.secondary)
                    .lineLimit(nil)
                    .fixedSize(horizontal: false, vertical: true)
                    .multilineTextAlignment(.leading)
                    .accessibilityIdentifier("home.dailyPoem.appreciation")
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
        .background(DesignTokens.ColorToken.quoteFill)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("home.dailyPoem")
    }

    @ViewBuilder
    private var dadMessageBlock: some View {
        if let note = HomeV6Policy.latestDadTextNote(session.home),
           let text = DadNoteTextPolicy.trimmedContent(note) {
            Button {
                session.openGrowthCalendar(date: note.targetDate)
            } label: {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .center, spacing: 10) {
                        Label(HomeV6Policy.dadMessageTitle, systemImage: "heart.text.square")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(DesignTokens.ColorToken.amberInk)
                        Spacer(minLength: 8)
                        Text(DadNoteTextPolicy.homeDatePill(note.targetDate))
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(Color(red: 154 / 255, green: 52 / 255, blue: 18 / 255))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(Color(red: 255 / 255, green: 237 / 255, blue: 213 / 255))
                            .clipShape(Capsule())
                            .overlay(
                                Capsule()
                                    .stroke(Color(red: 243 / 255, green: 211 / 255, blue: 176 / 255), lineWidth: 1)
                            )
                    }
                    Text(text)
                        .font(.system(size: 25, weight: .semibold))
                        .foregroundStyle(DesignTokens.ColorToken.messageInk)
                        .lineLimit(4)
                        .lineSpacing(8)
                        .multilineTextAlignment(.leading)
                    HStack {
                        Spacer()
                        Text(HomeV6Policy.dadMessageAction)
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(Color(red: 194 / 255, green: 65 / 255, blue: 12 / 255))
                    }
                }
                .padding(.horizontal, 26)
                .padding(.top, 24)
                .padding(.bottom, 22)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(DesignTokens.ColorToken.noteFill)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(Color(red: 240 / 255, green: 214 / 255, blue: 184 / 255), lineWidth: 1)
                )
                .shadow(color: Color(red: 89 / 255, green: 66 / 255, blue: 27 / 255).opacity(0.06), radius: 10, y: 4)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("home.dadMessage")
            .accessibilityLabel("\(HomeV6Policy.dadMessageTitle)，\(DadNoteTextPolicy.homeDatePill(note.targetDate))，\(text)")
            .accessibilityHint(HomeV6Policy.dadMessageAction)
        }
    }

    private var weekPersistCard: some View {
        let today = session.home?.businessDate ?? BusinessCalendar.businessDate(from: Date())
        let dots = HomeV6Policy.weekDots(today: today, days: session.weekCheckInDays)
        let count = HomeV6Policy.weekCheckedInCount(dots)
        return DCCard {
            GeometryReader { geo in
                let sideBySide = HomeV6Policy.weekPersistUsesSideBySide(innerWidth: Double(geo.size.width))
                let spacing = CGFloat(HomeV6Policy.weekColumnSpacing(innerWidth: Double(geo.size.width)))
                let columnWidth = CGFloat(HomeV6Policy.weekColumnMinWidth(innerWidth: Double(geo.size.width)))
                Group {
                    if sideBySide {
                        HStack(alignment: .center, spacing: 20) {
                            weekSummary(count: count)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            weekDayColumns(dots: dots, spacing: spacing, columnWidth: columnWidth, spread: false)
                        }
                    } else {
                        VStack(alignment: .leading, spacing: 12) {
                            weekSummary(count: count)
                            weekDayColumns(dots: dots, spacing: spacing, columnWidth: columnWidth, spread: true)
                        }
                    }
                }
                .frame(width: geo.size.width, height: geo.size.height, alignment: .center)
            }
            .frame(minHeight: 96)
        }
        .accessibilityIdentifier("home.weekPersist")
        .allowsHitTesting(false)
    }

    private func todayMasterCard(scrollInternally: Bool) -> some View {
        DCCard {
            VStack(alignment: .leading, spacing: 0) {
                masterHeader
                if scrollInternally {
                    ScrollView {
                        masterBody
                            .padding(.bottom, 20)
                    }
                } else {
                    masterBody
                }
                incompleteReasonArea
            }
            .frame(maxWidth: .infinity, maxHeight: scrollInternally ? .infinity : nil, alignment: .top)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("home.todayCheckIn")
    }

    private var masterHeader: some View {
        HStack(alignment: .center, spacing: 16) {
            if showsRing {
                homeProgressRing
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(HomeV6Policy.todayTitle)
                    .font(.system(size: 27, weight: .bold))
                if showsRing {
                    Text(progressCaption)
                        .font(.system(size: 17))
                        .foregroundStyle(DesignTokens.ColorToken.secondary)
                }
            }
            Spacer()
            if let streak = session.home?.checkIn.streakDays {
                HStack(spacing: 6) {
                    Image(systemName: "flame.fill").foregroundStyle(DesignTokens.ColorToken.honey)
                    Text("连续打卡 \(streak) 天")
                        .font(.system(size: 17, weight: .semibold))
                }
                .foregroundStyle(DesignTokens.ColorToken.amberInk)
                .padding(.horizontal, 15)
                .padding(.vertical, 8)
                .background(DesignTokens.ColorToken.amberFill)
                .clipShape(Capsule())
            }
            if showsShareEntry {
                Button {
                    if let date = session.home?.businessDate {
                        session.presentDailyShareCard(date: date, records: session.mergedTodayRecords())
                    }
                } label: {
                    Label(HomeV6Policy.generateTodayCard, systemImage: "photo")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(DesignTokens.ColorToken.shareInk)
                        .padding(.horizontal, 18)
                        .frame(height: 48)
                        .background(DesignTokens.ColorToken.shareFill)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(HomeV6Policy.generateTodayCard)
                .accessibilityIdentifier("home.shareToday")
            }
        }
        .frame(minHeight: 84)
        .padding(.bottom, 8)
    }

    private var masterBody: some View {
        VStack(alignment: .leading, spacing: 0) {
            planSection
            extraPracticeSection
            if session.planCompletePromptVisible || session.planCompleteBackfillVisible {
                allCompletePrompt
            }
        }
    }

    @ViewBuilder
    private var planSection: some View {
        if session.home?.plan.state == "rest", session.extraPracticeGroups.isEmpty {
            Text(HomeV6Policy.restDayCopy)
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(DesignTokens.ColorToken.reasonInk)
                .padding(.vertical, 24)
                .frame(maxWidth: .infinity)
        } else if session.home?.plan.state == "unplanned" || session.home == nil, session.extraPracticeGroups.isEmpty {
            VStack(spacing: 10) {
                Text(HomeV6Policy.unplannedTitle)
                    .font(DesignTokens.FontToken.cardTitle)
                Text(HomeV6Policy.unplannedDetail)
                    .foregroundStyle(DesignTokens.ColorToken.secondary)
                Button(HomeV6Policy.unplannedAction) { session.navigate(.weeklyPlan) }
                    .foregroundStyle(DesignTokens.ColorToken.mustBlue)
                    .dcMinTouch()
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 20)
        } else {
            ForEach(Array(visiblePlanItems.enumerated()), id: \.element.planItemId) { index, item in
                planRow(item, showDivider: index > 0)
            }
        }
    }

    private var extraPracticeSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            Rectangle()
                .fill(DesignTokens.ColorToken.extraDivider)
                .frame(height: 1)
                .padding(.top, 10)
            HStack(alignment: .center, spacing: 12) {
                Text(HomeV6Policy.extraPracticeTitle)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(DesignTokens.ColorToken.extraTitle)
                Text(HomeV6Policy.extraPracticeHint)
                    .font(.system(size: 15))
                    .foregroundStyle(DesignTokens.ColorToken.extraHint)
                Spacer()
                Button {
                    session.navigate(.recordPicker)
                } label: {
                    Text(HomeV6Policy.extraPracticeAction)
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(DesignTokens.ColorToken.dad)
                        .padding(.horizontal, 16)
                        .frame(minWidth: 92, minHeight: 44)
                        .background(DesignTokens.ColorToken.noteFill)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(DesignTokens.ColorToken.extraStroke, lineWidth: 1)
                        )
                }
                .buttonStyle(.plain)
                .frame(minWidth: 48, minHeight: 48)
                .accessibilityLabel("额外加练，记录计划外的活动")
                .accessibilityIdentifier("home.extraPractice")
            }
            .frame(minHeight: 48)
            .padding(.top, 8)
            ForEach(session.extraPracticeGroups, id: \.activityTypeId) { group in
                recordedGroupRow(group, planItem: nil, showDivider: false)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("home.extraSection")
    }

    private var allCompletePrompt: some View {
        VStack(alignment: .leading, spacing: 8) {
            if session.planCompletePromptVisible {
                Text(HomeV6Policy.allCompleteCopy)
                    .font(DesignTokens.FontToken.body)
                    .foregroundStyle(DesignTokens.ColorToken.choiceStrong)
            }
        }
        .padding(.top, 8)
    }

    @ViewBuilder
    private var incompleteReasonArea: some View {
        let unfinished = visiblePlanItems.filter { $0.status != "completed" }.count
        let planned = visiblePlanItems.count
        if HomeV6Policy.showsIncompleteReasonArea(
            planState: session.home?.plan.state,
            plannedCount: planned,
            unfinishedCount: unfinished
        ) {
            VStack(spacing: 10) {
                if showsExplainedCard {
                    explainedReasonBar
                }
                if session.shouldShowIncompleteReasonEntry {
                    incompleteEntryBar
                }
            }
            .padding(.top, 14)
        }
    }

    private var showsExplainedCard: Bool {
        IncompleteReasonPolicy.shouldShowExplainedCard(
            planState: session.home?.plan.state,
            items: session.incompletePlanItemStates,
            reasons: session.home?.incompleteReasons ?? []
        ) || (session.explainedSuccessVisible && visiblePlanItems.contains(where: { $0.status != "completed" }))
    }

    private var incompleteEntryBar: some View {
        Button {
            session.clearReasonDraftForNewEntry()
            session.overlay = .incompleteReason(.allRemaining)
        } label: {
            HStack(spacing: 12) {
                reasonIcon
                Text(IncompleteReasonPolicy.entryCopy)
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(DesignTokens.ColorToken.reasonInk)
                Spacer()
                Text(IncompleteReasonPolicy.writeActionCopy)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(DesignTokens.ColorToken.amberInk)
            }
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, minHeight: 64)
            .background(DesignTokens.ColorToken.noteFill)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(DesignTokens.ColorToken.reasonStroke, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(IncompleteReasonPolicy.entryCopy)
        .accessibilityIdentifier("home.incompleteReason")
    }

    private var explainedReasonBar: some View {
        HStack(spacing: 12) {
            reasonIcon
            Text(session.explainedReasonDisplay.isEmpty ? "已告诉爸爸：已说明原因" : session.explainedReasonDisplay)
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(DesignTokens.ColorToken.reasonInk)
                .lineLimit(2)
            Spacer()
            if session.canEditIncompleteReason {
                editButton(title: "修改", accessibility: "修改未完成原因") {
                    session.prepareIncompleteReasonDraftForEdit()
                    session.overlay = .incompleteReason(.allRemaining)
                }
                .accessibilityIdentifier("home.incompleteReason.edit")
            }
            if session.canWithdrawIncompleteReason {
                Button("撤回") {
                    Task { await session.withdrawIncompleteReason() }
                }
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(DesignTokens.ColorToken.amberInk)
                .frame(minWidth: 48, minHeight: 48)
                .accessibilityLabel("撤回今天的未完成说明")
                .accessibilityIdentifier("home.incompleteReason.withdraw")
            }
        }
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity, minHeight: 64)
        .background(DesignTokens.ColorToken.noteFill)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(DesignTokens.ColorToken.reasonStroke, lineWidth: 1)
        )
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("home.incompleteReason.explained")
    }

    private var reasonIcon: some View {
        Image(systemName: "text.bubble")
            .font(.system(size: 16, weight: .semibold))
            .foregroundStyle(DesignTokens.ColorToken.reasonIcon)
            .frame(width: 36, height: 36)
            .background(Color(red: 255 / 255, green: 239 / 255, blue: 221 / 255))
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func planRow(_ item: HomePlanItemDTO, showDivider: Bool) -> some View {
        let records = session.homeRecords(for: item.activityTypeId)
        let completed = item.status == "completed" || !records.isEmpty
        return VStack(spacing: 0) {
            if completed, let group = session.homeGroup(for: item.activityTypeId, name: item.name) {
                recordedGroupRow(group, planItem: item, showDivider: showDivider)
            } else if completed {
                completedPlaceholderRow(item, showDivider: showDivider)
            } else {
                unfinishedRow(item, showDivider: showDivider)
            }
        }
    }

    private func unfinishedRow(_ item: HomePlanItemDTO, showDivider: Bool) -> some View {
        HStack(spacing: 15) {
            activityIcon(code: item.code, iconKey: catalogType(item.activityTypeId)?.iconKey ?? item.code)
            Text(item.name)
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(DesignTokens.ColorToken.ink)
            Spacer()
            Button {
                session.navigate(.recordActivity(activityTypeId: item.activityTypeId, planItemId: item.planItemId, source: .plan))
            } label: {
                HStack(spacing: 6) {
                    Text(HomeV6Policy.goRecord)
                    Image(systemName: "chevron.right")
                }
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(DesignTokens.ColorToken.mustBlue)
                .padding(.horizontal, 17)
                .frame(minWidth: 136, minHeight: 50)
                .background(DesignTokens.ColorToken.mustFill)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(item.name)，去记一下")
            .accessibilityIdentifier("home.goRecord.\(item.name)")
        }
        .padding(.vertical, 18)
        .frame(minHeight: 96)
        .overlay(alignment: .top) {
            if showDivider {
                Rectangle().fill(DesignTokens.ColorToken.rowDivider).frame(height: 1).padding(.leading, 65)
            }
        }
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(session.highlightPending ? DesignTokens.ColorToken.honey : .clear, lineWidth: 2)
        )
    }

    private func completedPlaceholderRow(_ item: HomePlanItemDTO, showDivider: Bool) -> some View {
        HStack(spacing: 15) {
            activityIcon(code: item.code, iconKey: catalogType(item.activityTypeId)?.iconKey ?? item.code)
            Text(item.name)
                .font(.system(size: 22, weight: .semibold))
            Spacer()
            completedMark
        }
        .frame(minHeight: 96)
        .overlay(alignment: .top) {
            if showDivider {
                Rectangle().fill(DesignTokens.ColorToken.rowDivider).frame(height: 1).padding(.leading, 65)
            }
        }
    }

    private func recordedGroupRow(_ group: HomeActivityGroup, planItem: HomePlanItemDTO?, showDivider: Bool) -> some View {
        let type = catalogType(group.activityTypeId)
        let display = ActivityMetricDisplayPolicy.resolvedDisplay(
            payloadUnit: group.records.first?.unit,
            payloadMetricType: group.records.first?.metricType,
            catalogUnit: type?.unit,
            catalogMetricType: type?.metricType
        )
        let expanded = session.expandedHomeActivityIds.contains(group.activityTypeId)
        return VStack(spacing: 0) {
            HStack(spacing: 15) {
                activityIcon(code: type?.code ?? planItem?.code ?? "", iconKey: type?.iconKey ?? planItem?.code ?? "")
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(group.name)
                        .font(.system(size: 22, weight: .semibold))
                    Text(HomeV6Policy.scoreCaption(group: group, unit: display.unit, metricType: display.metricType))
                        .font(.system(size: 21, weight: .semibold).monospacedDigit())
                        .foregroundStyle(DesignTokens.ColorToken.ink)
                    if group.showsBreakthrough {
                        DCBadge("★ 新纪录", tone: .amber)
                    }
                    if let capsule = HomeV6Policy.countCapsule(group.count) {
                        Button(capsule) {
                            session.toggleHomeActivityExpansion(group.activityTypeId)
                        }
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(DesignTokens.ColorToken.secondary)
                        .padding(.horizontal, 10)
                        .frame(height: 28)
                        .background(DesignTokens.ColorToken.editFill)
                        .clipShape(Capsule())
                        .accessibilityLabel("今天记了 \(group.count) 次，展开查看")
                        .accessibilityIdentifier("home.count.\(group.name)")
                    }
                }
                Spacer()
                completedMark
                editButton(title: HomeV6Policy.editLabel, accessibility: "修改\(group.name)今日记录") {
                    handleMainEdit(group)
                }
                .accessibilityIdentifier("home.edit.\(group.name)")
            }
            .frame(minHeight: 96)
            .overlay(alignment: .top) {
                if showDivider {
                    Rectangle().fill(DesignTokens.ColorToken.rowDivider).frame(height: 1).padding(.leading, 65)
                }
            }
            if expanded, group.isMerged {
                ForEach(group.records, id: \.id) { record in
                    subRecordRow(record, name: group.name, unit: display.unit, metricType: display.metricType)
                }
            }
        }
    }

    private func subRecordRow(_ record: ActivityRecordDTO, name: String, unit: String?, metricType: String?) -> some View {
        let time = ActivityHistoryPolicy.timeCaption(record.completedAt)
        let score = RecordPresentationPolicy.scoreText(value: record.value, unit: unit ?? record.unit, metricType: metricType)
        return HStack {
            Text("\(time) · \(score)")
                .font(.system(size: 17))
                .foregroundStyle(DesignTokens.ColorToken.secondary)
            Spacer()
            editButton(title: HomeV6Policy.editLabel, accessibility: "修改 \(time) 的\(name)记录，\(score)") {
                session.openHomeRecordEdit(record: record)
            }
        }
        .padding(.leading, 65)
        .frame(minHeight: 56)
        .accessibilityIdentifier("home.edit.sub.\(record.id)")
    }

    private func handleMainEdit(_ group: HomeActivityGroup) {
        switch HomeRecordEditPolicy.actionForMainRow(records: group.records) {
        case .toggleSubrows(let typeId):
            session.toggleHomeActivityExpansion(typeId)
        case .openEditor(let recordId):
            if let record = group.records.first(where: { $0.id == recordId }) {
                session.openHomeRecordEdit(record: record)
            }
        case .blockedPending:
            session.banner = HomeV6Policy.pendingEditCopy
        }
    }

    private var completedMark: some View {
        HStack(spacing: 6) {
            Image(systemName: "checkmark")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(DesignTokens.ColorToken.choiceStrong)
                .frame(width: 29, height: 29)
                .background(DesignTokens.ColorToken.choiceFill)
                .clipShape(Circle())
            Text(HomeV6Policy.completedLabel)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(DesignTokens.ColorToken.choiceStrong)
        }
    }

    private func editButton(title: String, accessibility: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: "pencil")
                Text(title)
            }
            .font(.system(size: 17, weight: .medium))
            .foregroundStyle(DesignTokens.ColorToken.secondary)
            .padding(.horizontal, 16)
            .frame(minWidth: 92, minHeight: 44)
            .background(DesignTokens.ColorToken.editFill)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(DesignTokens.ColorToken.stroke, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .frame(minWidth: 48, minHeight: 48)
        .accessibilityLabel(accessibility)
    }

    private func activityIcon(code: String, iconKey: String) -> some View {
        ActivityGlyph(code: code, iconKey: iconKey, symbolSize: 28)
            .frame(width: 50, height: 50)
            .background(DesignTokens.ColorToken.paperSoft)
            .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
    }

    private var homeProgressRing: some View {
        let completed = completedCount
        let planned = plannedCount
        return ZStack {
            Circle().stroke(Color(red: 233 / 255, green: 239 / 255, blue: 234 / 255), lineWidth: 7)
            Circle()
                .trim(from: 0, to: planned == 0 ? 0 : CGFloat(completed) / CGFloat(planned))
                .stroke(DesignTokens.ColorToken.progressGreen, style: StrokeStyle(lineWidth: 7, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text("\(completed)/\(planned)")
                .font(.system(size: 19, weight: .bold).monospacedDigit())
        }
        .frame(width: 68, height: 68)
        .accessibilityLabel("已完成 \(completed)/\(planned) 项")
    }

    private var visiblePlanItems: [HomePlanItemDTO] {
        session.homePlanItems
    }

    private var plannedCount: Int {
        session.home?.checkIn.plannedCount ?? visiblePlanItems.count
    }

    private var completedCount: Int {
        session.home?.checkIn.completedCount ?? visiblePlanItems.filter { $0.status == "completed" }.count
    }

    private var progressCaption: String {
        HomeV6Policy.progressCaption(completed: completedCount, planned: plannedCount)
    }

    private var showsRing: Bool {
        HomeV6Policy.showsProgressRing(planState: session.home?.plan.state, plannedCount: plannedCount)
    }

    private var showsShareEntry: Bool {
        HomeV6Policy.showsShareEntry(hasValidRecord: !session.mergedTodayRecords().isEmpty)
    }

    private var catalog: [ActivityTypeDTO] { session.homeCatalog }

    private func catalogType(_ id: String) -> ActivityTypeDTO? {
        ActivityTypeIdentity.catalogEntry(matching: id, in: catalog)
    }

    private var avatar: some View {
        Circle()
            .fill(DesignTokens.ColorToken.noteFill)
            .frame(width: 90, height: 90)
            .overlay {
                if let image = session.dadAvatarImage {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                } else {
                    Image(systemName: "person.crop.circle.fill")
                        .resizable()
                        .scaledToFit()
                        .padding(8)
                        .foregroundStyle(DesignTokens.ColorToken.dad)
                }
            }
            .clipShape(Circle())
            .overlay(Circle().stroke(DesignTokens.ColorToken.avatarStroke, lineWidth: 2))
            .frame(width: 100, height: 100)
            .accessibilityLabel("爸爸头像")
    }

    private var greetingTitle: String {
        if let text = session.home?.greeting.greetingText, !text.isEmpty { return text }
        if session.nickname.isEmpty { return "每一次坚持都值得开心" }
        return "\(session.nickname)，今天也加油"
    }

    private var dateLabel: String {
        let date = session.home?.businessDate ?? BusinessCalendar.businessDate(from: Date())
        return "\(date.month)月\(date.day)日  \(BusinessCalendar.weekdayLabel(date))"
    }

    private func weekSummary(count: Int) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(HomeV6Policy.weekTitle)
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(DesignTokens.ColorToken.ink)
                .lineLimit(1)
                .fixedSize(horizontal: false, vertical: true)
            Text(HomeV6Policy.weekEncouragement(checkedInDays: count))
                .font(.system(size: 17))
                .foregroundStyle(DesignTokens.ColorToken.ink)
                .lineLimit(2)
                .minimumScaleFactor(0.9)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func weekDayColumns(dots: [HomeWeekDayDot], spacing: CGFloat, columnWidth: CGFloat, spread: Bool) -> some View {
        HStack(alignment: .center, spacing: spread ? 0 : spacing) {
            ForEach(Array(dots.enumerated()), id: \.element.date.iso) { index, dot in
                VStack(spacing: 6) {
                    Text(dot.weekdayLabel)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(dot.isToday ? DesignTokens.ColorToken.amberInk : DesignTokens.ColorToken.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(1)
                        .fixedSize(horizontal: true, vertical: true)
                        .frame(minWidth: columnWidth, minHeight: 18)
                        .accessibilityIdentifier("home.week.\(dot.weekdayLabel)")
                    ZStack {
                        Circle()
                            .fill(dotFill(dot))
                            .frame(width: 32, height: 32)
                        if dot.checkedIn {
                            Image(systemName: "checkmark")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(dot.isToday ? .white : DesignTokens.ColorToken.choiceStrong)
                        }
                    }
                }
                .frame(width: columnWidth)
                .accessibilityElement(children: .contain)
                .accessibilityHint(weekDotLabel(dot))
                if spread, index < dots.count - 1 {
                    Spacer(minLength: spacing)
                }
            }
        }
        .frame(maxWidth: spread ? .infinity : nil)
    }

    private func dotFill(_ dot: HomeWeekDayDot) -> Color {
        if dot.isToday, dot.checkedIn { return DesignTokens.ColorToken.dad }
        if dot.checkedIn { return DesignTokens.ColorToken.choiceFill }
        return DesignTokens.ColorToken.weekDot
    }

    private func weekDotLabel(_ dot: HomeWeekDayDot) -> String {
        if dot.isFuture { return "\(BusinessCalendar.weekdayLabel(dot.date))，还没到" }
        if dot.checkedIn { return "\(BusinessCalendar.weekdayLabel(dot.date))，已打卡" }
        return "\(BusinessCalendar.weekdayLabel(dot.date))，未打卡"
    }
}
