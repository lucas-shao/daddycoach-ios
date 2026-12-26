import Algorithms
import Domain
import SwiftUI
import Wire

public struct GrowthDailyDetailView: View {
    @Bindable var session: AppSession
    let initialDate: String
    @State private var dateISO: String
    @State private var detail: CheckInDetailDTO?
    @State private var isLoading = true
    @State private var errorMessage: String?

    public init(session: AppSession, date: String) {
        self.session = session
        self.initialDate = date
        _dateISO = State(initialValue: date)
    }

    public var body: some View {
        HStack(alignment: .top, spacing: 20) {
            GrowthSidebar(session: session, selected: .growthCalendar)
            content
        }
        .padding(DesignTokens.Space.landscapeMargin)
        .background(DesignTokens.ColorToken.paper.ignoresSafeArea())
        .navigationTitle("每日详情")
        .task(id: dateISO) { await reload() }
    }

    @ViewBuilder
    private var content: some View {
        if isLoading && detail == nil {
            DCLoadingState("正在打开这一天的记录…")
        } else if let errorMessage, detail == nil {
            GrowthLoadError(message: errorMessage) {
                Task { await reload() }
            }
        } else if let detail {
            detailBody(detail)
        } else {
            DCEmptyState(title: "这一天还没有记录", detail: "完成计划或兴趣运动后，会出现在这里")
        }
    }

    private func detailBody(_ detail: CheckInDetailDTO) -> some View {
        let date = detail.businessDate
        return HStack(alignment: .top, spacing: 20) {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    header(detail)
                    if ShareCardPolicy.canOfferSummaryEntry(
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
                        planItems: (detail.mandatory + detail.optional).map {
                            ShareCardPlanItemSnapshot(code: "", name: $0.name, status: $0.status, source: .mandatory)
                        }
                    ) {
                        HStack {
                            Spacer()
                            Button(ShareCardPolicy.generateDailyCard) {
                                session.presentDailyShareCard(date: detail.businessDate, detail: detail)
                            }
                            .font(.system(size: 18, weight: .bold))
                            .foregroundStyle(DesignTokens.ColorToken.mustBlue)
                            .padding(.horizontal, 16)
                            .frame(minHeight: 48)
                            .background(DesignTokens.ColorToken.mustFill)
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }
                    }
                    summaryCards(detail)
                    planCard(title: "必打卡", items: visibleItems(detail.mandatory), tone: .must, detail: detail)
                    planCard(title: "今日选择", items: visibleItems(detail.optional), tone: .choice, detail: detail)
                    if let summary = GrowthDailyDetailPolicy.incompleteSummary(mandatory: visibleItems(detail.mandatory), optional: visibleItems(detail.optional)) {
                        DCDegradedBanner(summary)
                    }
                    if visibleItems(detail.mandatory).isEmpty && visibleItems(detail.optional).isEmpty {
                        let empty = GrowthDailyDetailPolicy.emptyDayMessage(status: detail.checkIn.status)
                        DCEmptyState(title: empty.title, detail: empty.detail)
                    }
                }
            }
            sideColumn(detail, date: date)
                .frame(width: 340)
        }
    }

    private func header(_ detail: CheckInDetailDTO) -> some View {
        HStack {
            Text(GrowthDailyDetailPolicy.title(for: detail.businessDate))
                .font(DesignTokens.FontToken.planTitle)
            DCBadge(GrowthDailyDetailPolicy.checkInStatusLabel(detail.checkIn.status), tone: badgeTone(detail.checkIn.status))
            Spacer()
            Button {
                shift(-1)
            } label: {
                Image(systemName: "chevron.left").dcMinTouch()
            }
            Button {
                shift(1)
            } label: {
                Image(systemName: "chevron.right").dcMinTouch()
            }
        }
    }

    private func summaryCards(_ detail: CheckInDetailDTO) -> some View {
        HStack(spacing: 12) {
            metricCard("打卡时间", GrowthDailyDetailPolicy.clockCaption(detail.checkIn.checkedInAt).ifEmpty("—"))
            metricCard("今日计划", GrowthDailyDetailPolicy.planProgressCaption(planned: detail.checkIn.plannedCount, completed: detail.checkIn.completedCount))
            metricCard("连续打卡", "\(detail.checkIn.streakDays ?? 0) 天")
        }
    }

    private func metricCard(_ title: String, _ value: String) -> some View {
        DCCard {
            VStack(alignment: .leading, spacing: 8) {
                Text(title).font(DesignTokens.FontToken.caption).foregroundStyle(DesignTokens.ColorToken.secondary)
                Text(value).font(DesignTokens.FontToken.cardTitle)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func planCard(title: String, items: [CheckInDetailItemDTO], tone: DCBadge.Tone, detail: CheckInDetailDTO) -> some View {
        DCCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(title).font(DesignTokens.FontToken.cardTitle)
                    Spacer()
                    Text("\(items.filter { $0.status == "completed" }.count)/\(items.count)")
                        .foregroundStyle(DesignTokens.ColorToken.secondary)
                }
                if items.isEmpty {
                    Text("这一栏没有安排").foregroundStyle(DesignTokens.ColorToken.secondary)
                } else {
                    ForEach(items, id: \.planItemId) { item in
                        HStack(alignment: .top) {
                            Image(systemName: item.status == "completed" ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(item.status == "completed" ? DesignTokens.ColorToken.mustBlue : DesignTokens.ColorToken.secondary)
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text(item.name).font(DesignTokens.FontToken.body)
                                    if item.isBreakthrough == true {
                                        DCBadge("新纪录", tone: .amber)
                                    }
                                }
                                Text(GrowthDailyDetailPolicy.itemStatusCaption(item))
                                    .font(DesignTokens.FontToken.caption)
                                    .foregroundStyle(DesignTokens.ColorToken.secondary)
                                if let note = item.assignmentNote, !note.isEmpty {
                                    Text(note).font(DesignTokens.FontToken.caption).foregroundStyle(DesignTokens.ColorToken.secondary)
                                }
                            }
                            Spacer()
                            VStack(alignment: .trailing, spacing: 4) {
                                if let result = GrowthDailyDetailPolicy.resultCaption(item) {
                                    Text(result).font(DesignTokens.FontToken.body)
                                }
                                Text(GrowthDailyDetailPolicy.clockCaption(item.completedAt))
                                    .font(DesignTokens.FontToken.caption)
                                    .foregroundStyle(DesignTokens.ColorToken.secondary)
                                if item.status == "completed",
                                   let record = matchingRecord(for: item, detail: detail) {
                                    Button(ShareCardPolicy.generateSingleCard) {
                                        session.presentSingleShareCard(record: record, detail: detail)
                                    }
                                    .font(.system(size: 16, weight: .bold))
                                    .foregroundStyle(DesignTokens.ColorToken.mustBlue)
                                    .dcMinTouch()
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    private func sideColumn(_ detail: CheckInDetailDTO, date: BusinessDate) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                DCCard {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("兴趣与运动").font(DesignTokens.FontToken.cardTitle)
                        if detail.activities.isEmpty {
                            Text("这一天还没有兴趣运动记录")
                                .foregroundStyle(DesignTokens.ColorToken.secondary)
                        } else {
                            ForEach(visibleActivities(detail.activities), id: \.id) { activity in
                                HStack {
                                    Text(activity.name ?? catalogName(activity.activityTypeId))
                                    Spacer()
                                    Text(ActivityHistoryPolicy.scoreCaption(value: activity.value, unit: activity.unit, metricType: nil))
                                    if activity.isBreakthrough == true {
                                        DCBadge("新纪录", tone: .amber)
                                    }
                                    if let record = activityRecord(from: activity, date: detail.businessDate) {
                                        Button(ShareCardPolicy.generateSingleCard) {
                                            session.presentSingleShareCard(record: record, detail: detail)
                                        }
                                        .font(.system(size: 16, weight: .bold))
                                        .foregroundStyle(DesignTokens.ColorToken.mustBlue)
                                        .dcMinTouch()
                                    }
                                }
                            }
                        }
                    }
                }
                if GrowthDailyDetailPolicy.showsDadNote(detail.dadNote), let note = detail.dadNote {
                    DadNoteCard(
                        title: GrowthDailyDetailPolicy.dadNoteTitle(
                            for: date,
                            today: session.home?.businessDate ?? BusinessCalendar.businessDate(from: Date())
                        ),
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
        }
    }

    private func visibleItems(_ items: [CheckInDetailItemDTO]) -> [CheckInDetailItemDTO] {
        ActivityVisibilityPolicy.visibleCheckInItems(
            items,
            catalog: session.activityTypeCatalog.isEmpty ? session.activityTypes : session.activityTypeCatalog
        )
    }

    private func visibleActivities(_ items: [CheckInActivityDTO]) -> [CheckInActivityDTO] {
        guard !FeatureFlags.learningEnabled else { return items }
        let catalog = session.activityTypeCatalog.isEmpty ? session.activityTypes : session.activityTypeCatalog
        return items.filter { item in
            if let typeId = item.activityTypeId, let type = catalog.first(where: { $0.id == typeId || $0.code == typeId }) {
                return !ActivityVisibilityPolicy.isLearningType(type)
            }
            let name = item.name ?? catalogName(item.activityTypeId)
            return !ActivityVisibilityPolicy.isLearningPlanItem(code: "", name: name)
        }
    }

    private func matchingRecord(for item: CheckInDetailItemDTO, detail: CheckInDetailDTO) -> ActivityRecordDTO? {
        detail.activities.compactMap { activityRecord(from: $0, date: detail.businessDate) }
            .first { record in
                let name = record.name ?? catalogName(record.activityTypeId)
                return name == item.name
            }
    }

    private func activityRecord(from activity: CheckInActivityDTO, date: BusinessDate) -> ActivityRecordDTO? {
        guard let typeId = activity.activityTypeId else { return nil }
        return ActivityRecordDTO(
            id: activity.id,
            activityTypeId: typeId,
            name: activity.name,
            value: activity.value,
            unit: activity.unit,
            completedAt: activity.completedAt ?? "",
            businessDate: activity.businessDate ?? date,
            source: activity.source ?? "extra",
            isBreakthrough: activity.isBreakthrough ?? false,
            version: activity.version ?? 1
        )
    }

    private func catalogName(_ id: String?) -> String {
        guard let id else { return "兴趣运动" }
        let catalog = session.activityTypeCatalog.isEmpty ? session.activityTypes : session.activityTypeCatalog
        return catalog.first(where: { $0.id == id })?.name ?? "兴趣运动"
    }

    private func badgeTone(_ status: String) -> DCBadge.Tone {
        switch status {
        case "completed": return .must
        case "explained": return .amber
        case "partial": return .choice
        default: return .dad
        }
    }

    private func shift(_ days: Int) {
        guard let current = BusinessDate(iso: dateISO) else { return }
        dateISO = BusinessCalendar.addingDays(days, to: current).iso
    }

    private func reload() async {
        isLoading = true
        errorMessage = nil
        guard let date = GrowthDailyDetailPolicy.parseDate(dateISO) else {
            errorMessage = "日期格式不正确"
            isLoading = false
            return
        }
        do {
            await session.refreshActivityTypes()
            detail = try await session.loadCheckInDetail(date: date)
        } catch {
            errorMessage = PairingErrorPolicy.isTransportFailure(error)
                ? "现在连不上，这一天的记录还在，请检查网络后再试"
                : "这一天的详情暂时读不出来，请稍后再试"
        }
        isLoading = false
    }
}

private extension String {
    func ifEmpty(_ fallback: String) -> String {
        isEmpty ? fallback : self
    }
}
