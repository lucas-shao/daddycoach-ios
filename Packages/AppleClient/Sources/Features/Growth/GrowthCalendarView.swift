import Algorithms
import Domain
import SwiftUI
import Wire

public struct GrowthCalendarView: View {
    @Bindable var session: AppSession
    @State private var visibleMonth: YearMonth
    @State private var selectedDate: BusinessDate
    @State private var monthPayload: CheckInMonthDTO?
    @State private var selectedDetail: CheckInDetailDTO?
    @State private var isLoadingMonth = true
    @State private var isLoadingDetail = false
    @State private var monthError: String?
    @State private var detailError: String?

    public init(session: AppSession) {
        self.session = session
        let today = session.home?.businessDate ?? BusinessCalendar.businessDate(from: Date())
        _visibleMonth = State(initialValue: YearMonth(year: today.year, month: today.month))
        _selectedDate = State(initialValue: today)
    }

    public var body: some View {
        GeometryReader { proxy in
            let wide = proxy.size.width >= 980
            HStack(alignment: .top, spacing: 20) {
                GrowthSidebar(session: session, selected: .growthCalendar)
                if wide {
                    HStack(alignment: .top, spacing: 20) {
                        calendarCard
                        summaryCard
                            .frame(width: 340)
                    }
                } else {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 20) {
                            calendarCard
                            summaryCard
                        }
                    }
                }
            }
            .padding(DesignTokens.Space.landscapeMargin)
        }
        .background(DesignTokens.ColorToken.paper.ignoresSafeArea())
        .navigationTitle("成长记录")
        .task(id: visibleMonth.iso) { await reloadMonth() }
        .task(id: selectedDate.iso) { await reloadDetail() }
    }

    private var today: BusinessDate {
        session.home?.businessDate ?? BusinessCalendar.businessDate(from: Date())
    }

    private var cells: [GrowthCalendarCell] {
        GrowthCalendarPolicy.cells(
            month: visibleMonth,
            days: monthPayload?.days ?? [],
            today: today,
            selected: selectedDate
        )
    }

    private var calendarCard: some View {
        DCCard {
            VStack(alignment: .leading, spacing: 16) {
                monthHeader
                weekdayHeader
                if isLoadingMonth && monthPayload == nil {
                    DCLoadingState("正在读取这个月的打卡日历…")
                        .frame(minHeight: 240)
                } else {
                    if let monthError {
                        DCDegradedBanner(monthError)
                    }
                    monthGrid
                    legend
                }
            }
        }
    }

    private var monthHeader: some View {
        HStack(spacing: 12) {
            Button {
                shiftMonth(-1)
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(DesignTokens.ColorToken.ink)
                    .dcMinTouch()
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier(GrowthCalendarPolicy.previousMonthIdentifier)
            .accessibilityLabel("上一月")

            Text(GrowthCalendarPolicy.monthTitle(visibleMonth))
                .font(DesignTokens.FontToken.cardTitle)
                .foregroundStyle(DesignTokens.ColorToken.ink)
                .accessibilityIdentifier(GrowthCalendarPolicy.monthTitleIdentifier)
                .accessibilityAddTraits(.isHeader)

            Button {
                shiftMonth(1)
            } label: {
                Image(systemName: "chevron.right")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(DesignTokens.ColorToken.ink)
                    .dcMinTouch()
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier(GrowthCalendarPolicy.nextMonthIdentifier)
            .accessibilityLabel("下一月")

            Spacer()
            DCBadge("连续打卡 \(monthPayload?.streakDays ?? session.home?.checkIn.streakDays ?? 0) 天", tone: .amber)
            DCBadge("本月打卡 \(monthPayload?.monthCompletedDays ?? 0) 天", tone: .must)
        }
    }

    private var weekdayHeader: some View {
        HStack(spacing: 8) {
            ForEach(Array(GrowthCalendarPolicy.weekdayHeaders.enumerated()), id: \.offset) { _, title in
                Text(title)
                    .font(DesignTokens.FontToken.caption)
                    .foregroundStyle(DesignTokens.ColorToken.secondary)
                    .frame(maxWidth: .infinity)
                    .accessibilityHidden(true)
            }
        }
    }

    private var monthGrid: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 7)
        return LazyVGrid(columns: columns, spacing: 8) {
            ForEach(Array(cells.enumerated()), id: \.offset) { _, cell in
                switch cell {
                case .blank:
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(DesignTokens.ColorToken.paperSoft)
                        .frame(minHeight: DesignTokens.Touch.minimum)
                        .accessibilityHidden(true)
                case .day(let model):
                    dayCell(model)
                }
            }
        }
    }

    private func dayCell(_ model: GrowthCalendarDayModel) -> some View {
        Button {
            selectedDate = model.date
        } label: {
            VStack(spacing: 6) {
                Text("\(model.date.day)")
                    .font(.system(size: 18, weight: model.isToday || model.isSelected ? .bold : .semibold))
                    .foregroundStyle(dayNumberColor(model))
                statusMark(model)
            }
            .frame(maxWidth: .infinity, minHeight: 64)
            .background(dayBackground(model))
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(dayBorder(model), style: dayBorderStyle(model))
            )
        }
        .buttonStyle(.plain)
        .dcMinTouch()
        .accessibilityIdentifier(model.accessibilityIdentifier)
        .accessibilityLabel(model.accessibilityLabel)
        .accessibilityAddTraits(model.isSelected ? [.isSelected] : [])
    }

    @ViewBuilder
    private func statusMark(_ model: GrowthCalendarDayModel) -> some View {
        if model.isFuture {
            HStack(spacing: 3) {
                if model.showsPlanDot {
                    Circle()
                        .fill(DesignTokens.ColorToken.secondary.opacity(0.7))
                        .frame(width: 6, height: 6)
                } else {
                    Text(" ")
                        .font(.system(size: 10))
                }
            }
            .frame(height: 16)
        } else {
            Image(systemName: statusSymbol(model.status))
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(statusColor(model.status))
                .frame(height: 16)
        }
    }

    private var legend: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                legendItem("checkmark.circle.fill", "已打卡", DesignTokens.ColorToken.mustBlue)
                legendItem("circle.lefthalf.filled", "部分完成", DesignTokens.ColorToken.mustBlue)
                legendItem("circle", "未完成", DesignTokens.ColorToken.secondary)
                legendItem("text.bubble.fill", "已说明原因", DesignTokens.ColorToken.honey)
            }
            HStack(spacing: 12) {
                legendItem("moon.fill", "休息日", DesignTokens.ColorToken.secondary)
                legendItem("minus", "未排期", DesignTokens.ColorToken.secondary)
                HStack(spacing: 6) {
                    Circle()
                        .stroke(DesignTokens.ColorToken.mustBlue, style: StrokeStyle(lineWidth: 2, dash: [3, 3]))
                        .frame(width: 14, height: 14)
                    Text("今天")
                }
                .font(DesignTokens.FontToken.caption)
                .foregroundStyle(DesignTokens.ColorToken.secondary)
            }
        }
    }

    private func legendItem(_ symbol: String, _ title: String, _ color: Color) -> some View {
        HStack(spacing: 6) {
            Image(systemName: symbol)
                .foregroundStyle(color)
            Text(title)
        }
        .font(DesignTokens.FontToken.caption)
        .foregroundStyle(DesignTokens.ColorToken.secondary)
    }

    private var summaryCard: some View {
        DCCard {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text(GrowthCalendarPolicy.selectedDaySummaryTitle(date: selectedDate, today: today))
                        .font(DesignTokens.FontToken.cardTitle)
                    Spacer()
                    if let detail = selectedDetail {
                        let items = visibleItems(detail.resolvedItems)
                        if !items.isEmpty {
                            Text(PlanItemListPolicy.progressCaption(
                                completed: items.filter { $0.status == "completed" }.count,
                                planned: items.count
                            ))
                            .font(DesignTokens.FontToken.caption)
                            .foregroundStyle(DesignTokens.ColorToken.mustBlue)
                        }
                    }
                }
                DCBadge(
                    GrowthCalendarPolicy.statusLabel(selectedDetail?.checkIn.status ?? selectedStatus),
                    tone: badgeTone(selectedDetail?.checkIn.status ?? selectedStatus)
                )

                if isLoadingDetail && selectedDetail == nil {
                    DCLoadingState("正在读取这一天的摘要…")
                } else if let detailError, selectedDetail == nil {
                    Text(detailError)
                        .font(DesignTokens.FontToken.caption)
                        .foregroundStyle(DesignTokens.ColorToken.secondary)
                } else if let detail = selectedDetail {
                    summaryItems(items: visibleItems(detail.resolvedItems))
                    if visibleItems(detail.resolvedItems).isEmpty {
                        let empty = GrowthDailyDetailPolicy.emptyDayMessage(status: detail.checkIn.status)
                        Text(empty.title)
                            .font(DesignTokens.FontToken.body)
                        Text(empty.detail)
                            .font(DesignTokens.FontToken.caption)
                            .foregroundStyle(DesignTokens.ColorToken.secondary)
                    }
                    if GrowthDailyDetailPolicy.showsDadNote(detail.dadNote), let note = detail.dadNote {
                        DadNoteCard(
                            title: GrowthDailyDetailPolicy.dadNoteTitle(for: selectedDate, today: today),
                            content: note.content,
                            hasAudio: note.hasAudio,
                            durationSec: note.durationSec,
                            unread: note.readAt == nil,
                            transcriptAvailable: note.transcriptAvailable,
                            transcript: note.transcript,
                            isPlaying: session.playback.isPlaying && session.playback.mediaId == note.audioMediaId,
                            progress: session.playback.duration == 0 ? 0 : session.playback.current / session.playback.duration,
                            onPlay: { Task { await session.playDadNote(note) } }
                        )
                    }
                }

                if let detail = selectedDetail,
                   ShareCardPolicy.canOfferSummaryEntry(
                    records: detail.activities.compactMap { activity in
                        guard let typeId = activity.activityTypeId else { return nil }
                        return ShareCardRecordSnapshot(
                            id: activity.id,
                            activityTypeId: typeId,
                            name: activity.name,
                            value: activity.value,
                            unit: activity.unit,
                            completedAt: activity.completedAt ?? "",
                            businessDate: activity.businessDate ?? detail.businessDate,
                            source: activity.source ?? "extra",
                            isBreakthrough: activity.isBreakthrough ?? false,
                            version: activity.version ?? 1
                        )
                    },
                    catalog: session.shareCatalog,
                    planItems: visibleItems(detail.resolvedItems).map {
                        ShareCardPlanItemSnapshot(code: "", name: $0.name, status: $0.status, source: .mandatory)
                    }
                   ) {
                    DCButton(ShareCardPolicy.generateDailyCard, kind: .secondary) {
                        session.presentDailyShareCard(date: selectedDate, detail: detail)
                    }
                }
                DCButton("查看这一天的详情") {
                    session.navigate(.growthDailyDetail(date: GrowthCalendarPolicy.detailDateISO(selected: selectedDate)))
                }
                .accessibilityIdentifier(GrowthCalendarPolicy.detailButtonIdentifier)
            }
        }
    }

    private var selectedStatus: String {
        monthPayload?.days.first(where: { $0.businessDate == selectedDate })?.status
            ?? CheckInStatus.unplanned.rawValue
    }

    private func visibleItems(_ items: [CheckInDetailItemDTO]) -> [CheckInDetailItemDTO] {
        ActivityVisibilityPolicy.visibleCheckInItems(
            items,
            catalog: session.activityTypeCatalog.isEmpty ? session.activityTypes : session.activityTypeCatalog
        )
    }

    private func summaryItems(items: [CheckInDetailItemDTO]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            if !items.isEmpty {
                Text("今日计划")
                    .font(DesignTokens.FontToken.caption)
                    .foregroundStyle(DesignTokens.ColorToken.secondary)
                ForEach(items, id: \.planItemId) { item in
                    HStack {
                        Image(systemName: item.status == "completed" ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(item.status == "completed" ? DesignTokens.ColorToken.mustBlue : DesignTokens.ColorToken.secondary)
                        Text(item.name)
                            .font(DesignTokens.FontToken.body)
                        Spacer()
                        Text(GrowthDailyDetailPolicy.itemStatusCaption(item))
                            .font(DesignTokens.FontToken.caption)
                            .foregroundStyle(DesignTokens.ColorToken.secondary)
                    }
                }
            }
        }
    }

    private func shiftMonth(_ delta: Int) {
        let next = GrowthCalendarPolicy.addingMonths(delta, to: visibleMonth)
        visibleMonth = next
        selectedDate = GrowthCalendarPolicy.selectedDate(afterShowing: next, today: today, previous: selectedDate)
        monthPayload = nil
        selectedDetail = nil
        monthError = nil
        detailError = nil
    }

    private func reloadMonth() async {
        isLoadingMonth = true
        monthError = nil
        do {
            monthPayload = try await session.loadCheckInMonth(visibleMonth)
        } catch {
            monthError = PairingErrorPolicy.isTransportFailure(error)
                ? "现在连不上，日历还在，请检查网络后再试"
                : "这个月的打卡日历暂时读不出来，请稍后再试"
        }
        isLoadingMonth = false
    }

    private func reloadDetail() async {
        isLoadingDetail = true
        detailError = nil
        do {
            selectedDetail = try await session.loadCheckInDetail(date: selectedDate)
        } catch {
            selectedDetail = nil
            detailError = PairingErrorPolicy.isTransportFailure(error)
                ? "现在连不上，这一天的摘要还在，请检查网络后再试"
                : "这一天的摘要暂时读不出来，请稍后再试"
        }
        isLoadingDetail = false
    }

    private func dayNumberColor(_ model: GrowthCalendarDayModel) -> Color {
        if model.isFuture { return DesignTokens.ColorToken.secondary }
        return DesignTokens.ColorToken.ink
    }

    private func dayBackground(_ model: GrowthCalendarDayModel) -> Color {
        if model.isSelected { return DesignTokens.ColorToken.mustFill }
        if model.isFuture { return DesignTokens.ColorToken.paperSoft }
        return DesignTokens.ColorToken.surface
    }

    private func dayBorder(_ model: GrowthCalendarDayModel) -> Color {
        if model.isSelected { return DesignTokens.ColorToken.mustBlue }
        if model.isToday { return DesignTokens.ColorToken.mustBlue }
        return DesignTokens.ColorToken.stroke
    }

    private func dayBorderStyle(_ model: GrowthCalendarDayModel) -> StrokeStyle {
        if model.isToday && !model.isSelected {
            return StrokeStyle(lineWidth: 2, dash: [4, 3])
        }
        return StrokeStyle(lineWidth: model.isSelected ? 2 : 1)
    }

    private func statusSymbol(_ status: String) -> String {
        switch GrowthCalendarPolicy.mappedStatus(status) {
        case CheckInStatus.completed.rawValue: return "checkmark.circle.fill"
        case CheckInStatus.partial.rawValue: return "circle.lefthalf.filled"
        case CheckInStatus.explained.rawValue: return "text.bubble.fill"
        case CheckInStatus.rest.rawValue: return "moon.fill"
        case CheckInStatus.pending.rawValue: return "circle"
        default: return "minus"
        }
    }

    private func statusColor(_ status: String) -> Color {
        switch GrowthCalendarPolicy.mappedStatus(status) {
        case CheckInStatus.completed.rawValue, CheckInStatus.partial.rawValue:
            return DesignTokens.ColorToken.mustBlue
        case CheckInStatus.explained.rawValue:
            return DesignTokens.ColorToken.honey
        default:
            return DesignTokens.ColorToken.secondary
        }
    }

    private func badgeTone(_ status: String) -> DCBadge.Tone {
        switch status {
        case CheckInStatus.completed.rawValue: return .must
        case CheckInStatus.explained.rawValue: return .amber
        case CheckInStatus.partial.rawValue: return .choice
        default: return .dad
        }
    }
}
