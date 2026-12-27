import Algorithms
import Domain
import SwiftUI
import UIKit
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

    public init(session: AppSession, initialDateISO: String? = nil) {
        self.session = session
        let today = session.home?.businessDate ?? BusinessCalendar.businessDate(from: Date())
        let focused = initialDateISO.flatMap(BusinessDate.init(iso:))
            ?? session.growthFocusDateISO.flatMap(BusinessDate.init(iso:))
            ?? session.growthCalendarSelectedDate
            ?? today
        let month = session.growthCalendarVisibleMonth
            ?? YearMonth(year: focused.year, month: focused.month)
        _visibleMonth = State(initialValue: month)
        _selectedDate = State(initialValue: focused)
        _monthPayload = State(initialValue: session.cachedCheckInMonths[month.iso])
        _selectedDetail = State(initialValue: session.cachedCheckInDetails[focused.iso])
        _isLoadingMonth = State(initialValue: session.cachedCheckInMonths[month.iso] == nil)
        _isLoadingDetail = State(initialValue: session.cachedCheckInDetails[focused.iso] == nil)
    }

    public var body: some View {
        GeometryReader { proxy in
            let wide = proxy.size.width >= 900
            if wide {
                HStack(alignment: .top, spacing: 24) {
                    calendarCard
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    detailCard
                        .frame(width: max(proxy.size.width * 0.44 - 12, 360), alignment: .top)
                        .frame(maxHeight: .infinity)
                }
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        calendarCard
                        detailCard
                    }
                }
            }
        }
        .task(id: visibleMonth.iso) { await reloadMonth() }
        .task(id: selectedDate.iso) { await reloadDetail() }
        .onAppear {
            session.growthFocusDateISO = nil
            session.growthCalendarVisibleMonth = visibleMonth
            session.growthCalendarSelectedDate = selectedDate
        }
        .onChange(of: visibleMonth) { _, month in
            session.growthCalendarVisibleMonth = month
        }
        .onChange(of: selectedDate) { _, date in
            session.growthCalendarSelectedDate = date
        }
    }

    private var today: BusinessDate {
        session.home?.businessDate ?? BusinessCalendar.businessDate(from: Date())
    }

    private var catalog: [ActivityTypeDTO] {
        session.activityTypeCatalog.isEmpty ? session.activityTypes : session.activityTypeCatalog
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
                    Divider().overlay(DesignTokens.ColorToken.stroke)
                    legend
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("growth.calendar.card")
    }

    private var monthHeader: some View {
        HStack(spacing: 12) {
            monthArrow("chevron.left", identifier: GrowthCalendarPolicy.previousMonthIdentifier, label: "上一月") {
                shiftMonth(-1)
            }
            Text(GrowthCalendarPolicy.monthTitle(visibleMonth))
                .font(.system(size: 28, weight: .bold))
                .foregroundStyle(DesignTokens.ColorToken.ink)
                .accessibilityIdentifier(GrowthCalendarPolicy.monthTitleIdentifier)
                .accessibilityAddTraits(.isHeader)
            monthArrow("chevron.right", identifier: GrowthCalendarPolicy.nextMonthIdentifier, label: "下一月") {
                shiftMonth(1)
            }
            Spacer()
            streakPill("连续打卡 \(monthPayload?.streakDays ?? session.home?.checkIn.streakDays ?? 0) 天")
            monthPill("本月打卡 \(monthPayload?.monthCompletedDays ?? 0) 天")
        }
    }

    private func monthArrow(_ symbol: String, identifier: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(DesignTokens.ColorToken.ink)
                .frame(width: 48, height: 48)
                .background(DesignTokens.ColorToken.surface)
                .clipShape(Circle())
                .overlay(Circle().stroke(DesignTokens.ColorToken.stroke, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(identifier)
        .accessibilityLabel(label)
    }

    private func streakPill(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(Color(red: 166 / 255, green: 72 / 255, blue: 10 / 255))
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Color(red: 255 / 255, green: 243 / 255, blue: 221 / 255))
            .clipShape(Capsule())
    }

    private func monthPill(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(Color(red: 33 / 255, green: 90 / 255, blue: 204 / 255))
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Color(red: 239 / 255, green: 246 / 255, blue: 255 / 255))
            .clipShape(Capsule())
    }

    private var weekdayHeader: some View {
        HStack(spacing: 8) {
            ForEach(Array(GrowthCalendarPolicy.weekdayHeaders.enumerated()), id: \.offset) { _, title in
                Text(title)
                    .font(.system(size: 17))
                    .foregroundStyle(Color(red: 138 / 255, green: 144 / 255, blue: 160 / 255))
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
                    Color.clear
                        .frame(minHeight: 72)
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
                    .font(.system(size: 24, weight: model.isSelected ? .bold : .semibold))
                    .foregroundStyle(dayNumberColor(model))
                statusMark(model)
            }
            .frame(maxWidth: .infinity, minHeight: 72)
            .background(dayBackground(model))
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(dayBorder(model), lineWidth: model.isSelected ? 2.5 : 1)
            )
            .shadow(color: model.isSelected ? Color(red: 37 / 255, green: 99 / 255, blue: 235 / 255).opacity(0.18) : .clear, radius: 4)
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
            Circle()
                .fill(Color(red: 196 / 255, green: 200 / 255, blue: 208 / 255))
                .frame(width: 7, height: 7)
                .frame(height: 16)
        } else {
            statusGlyph(model.status)
                .frame(height: 16)
        }
    }

    @ViewBuilder
    private func statusGlyph(_ status: String) -> some View {
        switch GrowthCalendarPolicy.mappedStatus(status) {
        case CheckInStatus.completed.rawValue:
            Image(systemName: "checkmark")
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 16, height: 16)
                .background(DesignTokens.ColorToken.mustBlue)
                .clipShape(Circle())
        case CheckInStatus.partial.rawValue:
            Image(systemName: "circle.lefthalf.filled")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(DesignTokens.ColorToken.mustBlue)
        case CheckInStatus.explained.rawValue:
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(DesignTokens.ColorToken.honey)
                .frame(width: 10, height: 10)
        case CheckInStatus.rest.rawValue:
            Image(systemName: "moon.fill")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(DesignTokens.ColorToken.secondary)
        case CheckInStatus.pending.rawValue:
            Circle()
                .stroke(DesignTokens.ColorToken.secondary, lineWidth: 1.5)
                .frame(width: 14, height: 14)
        default:
            Text("–")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(DesignTokens.ColorToken.secondary)
        }
    }

    private var legend: some View {
        HStack(spacing: 14) {
            legendCheck("已打卡")
            legendItem("circle.lefthalf.filled", "部分完成", DesignTokens.ColorToken.mustBlue)
            legendItem("circle", "未完成", DesignTokens.ColorToken.secondary)
            legendItem("moon.fill", "休息日", DesignTokens.ColorToken.secondary)
            HStack(spacing: 6) {
                Text("–").foregroundStyle(DesignTokens.ColorToken.secondary)
                Text("未排期")
            }
            HStack(spacing: 6) {
                Circle()
                    .fill(Color(red: 196 / 255, green: 200 / 255, blue: 208 / 255))
                    .frame(width: 7, height: 7)
                Text("之后的日子")
            }
        }
        .font(.system(size: 13))
        .foregroundStyle(DesignTokens.ColorToken.secondary)
    }

    private func legendCheck(_ title: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: "checkmark")
                .font(.system(size: 8, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 14, height: 14)
                .background(DesignTokens.ColorToken.mustBlue)
                .clipShape(Circle())
            Text(title)
        }
    }

    private func legendItem(_ symbol: String, _ title: String, _ color: Color) -> some View {
        HStack(spacing: 6) {
            Image(systemName: symbol).foregroundStyle(color)
            Text(title)
        }
    }

    private var detailCard: some View {
        DCCard {
            VStack(alignment: .leading, spacing: 0) {
                detailHeader
                    .padding(.bottom, 16)
                if isLoadingDetail && selectedDetail == nil {
                    DCLoadingState("正在读取这一天的打卡详情…")
                    Spacer()
                } else if let detailError, selectedDetail == nil {
                    Text(detailError)
                        .font(DesignTokens.FontToken.caption)
                        .foregroundStyle(DesignTokens.ColorToken.secondary)
                    Spacer()
                } else {
                    ScrollView {
                        detailBody
                            .padding(.bottom, 8)
                    }
                    dadNoteSection
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("growth.detail.card")
    }

    private var detailHeader: some View {
        HStack(alignment: .center, spacing: 10) {
            Text(GrowthDailyDetailPolicy.headerTitle(date: selectedDate, today: today))
                .font(.system(size: 28, weight: .bold))
                .foregroundStyle(DesignTokens.ColorToken.ink)
                .accessibilityIdentifier("growth.detail.title")
            if let capsule = statusCapsuleText {
                statusCapsule(capsule)
            }
            Spacer(minLength: 8)
            if showsSummaryButton, let detail = selectedDetail {
                Button {
                    session.presentDailyShareCard(date: selectedDate, detail: detail)
                } label: {
                    Label(GrowthDailyDetailPolicy.generateDailyCard, systemImage: "photo")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(DesignTokens.ColorToken.shareInk)
                        .padding(.horizontal, 12)
                        .frame(height: 44)
                        .background(DesignTokens.ColorToken.shareFill)
                        .clipShape(Capsule())
                        .overlay(Capsule().stroke(Color(red: 225 / 255, green: 232 / 255, blue: 242 / 255), lineWidth: 1))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("growth.detail.share")
            }
        }
    }

    private var statusCapsuleText: String? {
        let status = selectedDetail?.checkIn.status ?? selectedStatus
        let planned = selectedDetail?.checkIn.plannedCount ?? monthPayload?.days.first(where: { $0.businessDate == selectedDate })?.plannedCount ?? 0
        let completed = selectedDetail?.checkIn.completedCount ?? monthPayload?.days.first(where: { $0.businessDate == selectedDate })?.completedCount ?? 0
        return GrowthDailyDetailPolicy.statusCapsule(
            date: selectedDate,
            today: today,
            status: status,
            completed: completed,
            planned: planned
        )
    }

    private func statusCapsule(_ text: String) -> some View {
        let status = selectedDetail?.checkIn.status ?? selectedStatus
        return HStack(spacing: 6) {
            if status == CheckInStatus.rest.rawValue {
                Image(systemName: "moon.fill")
            }
            Text(text)
        }
        .font(.system(size: 15, weight: .semibold))
        .foregroundStyle(capsuleInk(status))
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(capsuleFill(status))
        .clipShape(Capsule())
        .accessibilityIdentifier("growth.detail.status")
    }

    @ViewBuilder
    private var detailBody: some View {
        let kind = GrowthDailyDetailPolicy.dayKind(
            date: selectedDate,
            today: today,
            status: selectedDetail?.checkIn.status ?? selectedStatus
        )
        VStack(alignment: .leading, spacing: 18) {
            switch kind {
            case .future:
                emptyState(GrowthDailyDetailPolicy.futureDayCopy)
            case .rest:
                restState
                extraSection
                incompleteSection
            case .unplanned:
                planSection(items: [], emptyCopy: GrowthDailyDetailPolicy.noPlanCopy)
                extraSection
                incompleteSection
            case .planned:
                planSection(items: visibleItems(selectedDetail?.resolvedItems ?? []), emptyCopy: GrowthDailyDetailPolicy.noPlanCopy)
                extraSection
                incompleteSection
            }
        }
    }

    private var restState: some View {
        VStack(spacing: 12) {
            Image(systemName: "moon.fill")
                .font(.system(size: 28))
                .foregroundStyle(DesignTokens.ColorToken.secondary)
            Text(GrowthDailyDetailPolicy.restDayCopy)
                .font(.system(size: 20, weight: .medium))
                .foregroundStyle(DesignTokens.ColorToken.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 28)
    }

    private func emptyState(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 20, weight: .medium))
            .foregroundStyle(DesignTokens.ColorToken.secondary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 36)
    }

    private func planSection(items: [CheckInDetailItemDTO], emptyCopy: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(GrowthDailyDetailPolicy.todayPlanTitle)
                .font(.system(size: 19, weight: .bold))
                .foregroundStyle(Color(red: 59 / 255, green: 70 / 255, blue: 88 / 255))
                .padding(.bottom, 8)
            if items.isEmpty {
                Text(emptyCopy)
                    .font(.system(size: 18))
                    .foregroundStyle(DesignTokens.ColorToken.secondary)
                    .padding(.vertical, 12)
            } else {
                ForEach(Array(items.enumerated()), id: \.element.planItemId) { index, item in
                    planRow(item, showDivider: index > 0)
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("growth.detail.plan")
    }

    private func planRow(_ item: CheckInDetailItemDTO, showDivider: Bool) -> some View {
        let completed = item.status == PlanItemStatus.completed.rawValue
        let type = catalogType(for: item)
        return HStack(spacing: 12) {
            Image(systemName: completed ? "checkmark" : "circle")
                .font(.system(size: completed ? 13 : 18, weight: .bold))
                .foregroundStyle(completed ? .white : DesignTokens.ColorToken.secondary)
                .frame(width: 28, height: 28)
                .background(completed ? DesignTokens.ColorToken.progressGreen : Color.clear)
                .clipShape(Circle())
                .overlay(
                    Circle().stroke(completed ? Color.clear : DesignTokens.ColorToken.secondary, lineWidth: 1.5)
                )
            ActivityGlyph(code: type?.code ?? item.code ?? "", iconKey: type?.iconKey ?? item.code ?? "", symbolSize: 24)
                .frame(width: 44, height: 44)
                .background(DesignTokens.ColorToken.paperSoft)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            Text(item.name)
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(DesignTokens.ColorToken.ink)
            Spacer()
            Text(GrowthDailyDetailPolicy.planRowValue(item, activities: selectedDetail?.activities ?? [], catalog: catalog))
                .font(.system(size: completed ? 21 : 18, weight: completed ? .bold : .medium))
                .foregroundStyle(completed ? DesignTokens.ColorToken.ink : Color(red: 138 / 255, green: 144 / 255, blue: 160 / 255))
        }
        .frame(minHeight: 74)
        .overlay(alignment: .top) {
            if showDivider {
                Rectangle().fill(DesignTokens.ColorToken.rowDivider).frame(height: 1)
            }
        }
    }

    @ViewBuilder
    private var extraSection: some View {
        let groups = extraGroups
        if !groups.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                Rectangle()
                    .fill(Color(red: 237 / 255, green: 232 / 255, blue: 222 / 255))
                    .frame(height: 1)
                    .padding(.bottom, 12)
                HStack(spacing: 8) {
                    Text(GrowthDailyDetailPolicy.extraPracticeTitle)
                        .font(.system(size: 19, weight: .bold))
                        .foregroundStyle(Color(red: 59 / 255, green: 70 / 255, blue: 88 / 255))
                    Text(GrowthDailyDetailPolicy.extraPracticeHint)
                        .font(.system(size: 15))
                        .foregroundStyle(DesignTokens.ColorToken.extraHint)
                }
                .padding(.bottom, 4)
                ForEach(groups, id: \.activityTypeId) { group in
                    extraRow(group)
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("growth.detail.extra")
        }
    }

    private func extraRow(_ group: GrowthExtraPracticeGroup) -> some View {
        let type = GrowthDailyDetailPolicy.catalogType(
            activityTypeId: group.activityTypeId,
            code: group.records.first?.activityCode,
            name: group.name,
            catalog: catalog
        )
        let display = ActivityMetricDisplayPolicy.resolvedDisplay(
            payloadUnit: group.records.first?.unit,
            payloadMetricType: group.records.first?.metricType,
            catalogUnit: type?.unit,
            catalogMetricType: type?.metricType
        )
        let parts = GrowthDailyDetailPolicy.extraScoreParts(group: group, unit: display.unit, metricType: display.metricType)
        return HStack(spacing: 12) {
            Image(systemName: "checkmark")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 28, height: 28)
                .background(DesignTokens.ColorToken.progressGreen)
                .clipShape(Circle())
            ActivityGlyph(code: type?.code ?? "", iconKey: type?.iconKey ?? "", symbolSize: 24)
                .frame(width: 44, height: 44)
                .background(DesignTokens.ColorToken.paperSoft)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            Text(group.name)
                .font(.system(size: 22, weight: .semibold))
            Spacer()
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(parts.primary)
                    .font(.system(size: 21, weight: .bold))
                if let total = parts.total {
                    Text(total)
                        .font(.system(size: 17))
                        .foregroundStyle(Color(red: 138 / 255, green: 144 / 255, blue: 160 / 255))
                }
            }
        }
        .frame(minHeight: 74)
    }

    @ViewBuilder
    private var incompleteSection: some View {
        if let reason = GrowthDailyDetailPolicy.activeIncompleteReason(selectedDetail?.resolvedIncompleteReasons ?? []) {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "text.bubble")
                    .foregroundStyle(DesignTokens.ColorToken.reasonIcon)
                Text(GrowthDailyDetailPolicy.incompleteReasonCopy(reason))
                    .font(.system(size: 18))
                    .foregroundStyle(Color(red: 107 / 255, green: 90 / 255, blue: 72 / 255))
                Spacer()
            }
            .padding(16)
            .background(Color(red: 255 / 255, green: 247 / 255, blue: 237 / 255))
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(Color(red: 247 / 255, green: 227 / 255, blue: 207 / 255), lineWidth: 1)
            )
            .accessibilityIdentifier("growth.detail.reason")
        }
    }

    @ViewBuilder
    private var dadNoteSection: some View {
        if GrowthDailyDetailPolicy.showsDadNote(selectedDetail?.dadNote),
           let note = selectedDetail?.dadNote,
           let text = DadNoteTextPolicy.trimmedContent(note) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    dadAvatar
                    Text(GrowthDailyDetailPolicy.dadNoteTitle)
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(Color(red: 166 / 255, green: 72 / 255, blue: 10 / 255))
                    Spacer()
                    if let caption = DadNoteTextPolicy.savedAtCaption(note.savedAt) {
                        Text(caption)
                            .font(.system(size: 15))
                            .foregroundStyle(Color(red: 160 / 255, green: 138 / 255, blue: 112 / 255))
                    }
                }
                Text(text)
                    .font(.system(size: 24))
                    .foregroundStyle(DesignTokens.ColorToken.messageInk)
                    .lineSpacing(12)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 22)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(red: 255 / 255, green: 247 / 255, blue: 237 / 255))
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(Color(red: 243 / 255, green: 223 / 255, blue: 198 / 255), lineWidth: 1)
            )
            .padding(.top, 16)
            .accessibilityIdentifier("growth.detail.dadNote")
        }
    }

    private var dadAvatar: some View {
        Circle()
            .fill(DesignTokens.ColorToken.noteFill)
            .frame(width: 48, height: 48)
            .overlay {
                if let image = session.dadAvatarImage {
                    Image(uiImage: image).resizable().scaledToFill()
                } else {
                    Image(systemName: "person.crop.circle.fill")
                        .resizable()
                        .scaledToFit()
                        .padding(6)
                        .foregroundStyle(DesignTokens.ColorToken.dad)
                }
            }
            .clipShape(Circle())
            .overlay(Circle().stroke(DesignTokens.ColorToken.avatarStroke, lineWidth: 2))
    }

    private var extraGroups: [GrowthExtraPracticeGroup] {
        GrowthDailyDetailPolicy.extraPracticeGroups(
            activities: selectedDetail?.activities ?? [],
            planItems: visibleItems(selectedDetail?.resolvedItems ?? []),
            catalog: catalog
        )
    }

    private var showsSummaryButton: Bool {
        guard let detail = selectedDetail else { return false }
        let records = detail.activities.compactMap { activity -> ShareCardRecordSnapshot? in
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
        }
        let hasValid = ShareCardPolicy.canOfferSummaryEntry(
            records: records,
            catalog: session.shareCatalog,
            planItems: visibleItems(detail.resolvedItems).map {
                ShareCardPlanItemSnapshot(code: $0.code ?? "", name: $0.name, status: $0.status, source: .mandatory)
            }
        )
        return GrowthDailyDetailPolicy.showsSummaryButton(date: selectedDate, today: today, hasValidRecords: hasValid)
    }

    private var selectedStatus: String {
        monthPayload?.days.first(where: { $0.businessDate == selectedDate })?.status
            ?? CheckInStatus.unplanned.rawValue
    }

    private func visibleItems(_ items: [CheckInDetailItemDTO]) -> [CheckInDetailItemDTO] {
        ActivityVisibilityPolicy.visibleCheckInItems(items, catalog: catalog)
    }

    private func catalogType(for item: CheckInDetailItemDTO) -> ActivityTypeDTO? {
        GrowthDailyDetailPolicy.catalogType(for: item, catalog: catalog)
    }

    private func shiftMonth(_ delta: Int) {
        let next = GrowthCalendarPolicy.addingMonths(delta, to: visibleMonth)
        visibleMonth = next
        selectedDate = GrowthCalendarPolicy.selectedDate(afterShowing: next, today: today, previous: selectedDate)
        monthPayload = session.cachedCheckInMonths[next.iso]
        selectedDetail = session.cachedCheckInDetails[selectedDate.iso]
        monthError = nil
        detailError = nil
        isLoadingMonth = monthPayload == nil
        isLoadingDetail = selectedDetail == nil
        session.growthCalendarVisibleMonth = visibleMonth
        session.growthCalendarSelectedDate = selectedDate
    }

    private func reloadMonth() async {
        let requested = visibleMonth
        if let cached = session.cachedCheckInMonths[requested.iso] {
            monthPayload = cached
            isLoadingMonth = false
        } else {
            isLoadingMonth = true
        }
        monthError = nil
        do {
            let payload = try await session.loadCheckInMonth(requested)
            guard visibleMonth == requested else { return }
            monthPayload = payload
        } catch {
            guard visibleMonth == requested else { return }
            if monthPayload == nil {
                monthError = PairingErrorPolicy.isTransportFailure(error)
                    ? "现在连不上，日历还在，请检查网络后再试"
                    : "这个月的打卡日历暂时读不出来，请稍后再试"
            }
        }
        if visibleMonth == requested {
            isLoadingMonth = false
        }
    }

    private func reloadDetail() async {
        let requested = selectedDate
        if let cached = session.cachedCheckInDetails[requested.iso] {
            selectedDetail = cached
            isLoadingDetail = false
        } else {
            isLoadingDetail = selectedDetail?.businessDate != requested
        }
        detailError = nil
        do {
            await session.ensureActivityTypesAvailable()
            let detail = try await session.loadCheckInDetail(date: requested)
            guard selectedDate == requested else { return }
            selectedDetail = detail
            session.prefetchAdjacentCheckInDetails(around: requested)
        } catch {
            guard selectedDate == requested else { return }
            if selectedDetail?.businessDate != requested {
                selectedDetail = nil
                detailError = PairingErrorPolicy.isTransportFailure(error)
                    ? "现在连不上，这一天的记录还在，请检查网络后再试"
                    : "这一天的详情暂时读不出来，请稍后再试"
            }
        }
        if selectedDate == requested {
            isLoadingDetail = false
        }
    }

    private func dayNumberColor(_ model: GrowthCalendarDayModel) -> Color {
        if model.isSelected { return Color(red: 29 / 255, green: 78 / 255, blue: 216 / 255) }
        if model.isFuture { return Color(red: 138 / 255, green: 144 / 255, blue: 160 / 255) }
        return DesignTokens.ColorToken.ink
    }

    private func dayBackground(_ model: GrowthCalendarDayModel) -> Color {
        if model.isSelected { return Color(red: 245 / 255, green: 249 / 255, blue: 255 / 255) }
        return Color(red: 252 / 255, green: 251 / 255, blue: 248 / 255)
    }

    private func dayBorder(_ model: GrowthCalendarDayModel) -> Color {
        if model.isSelected { return Color(red: 37 / 255, green: 99 / 255, blue: 235 / 255) }
        return Color(red: 238 / 255, green: 233 / 255, blue: 223 / 255)
    }

    private func capsuleFill(_ status: String) -> Color {
        switch status {
        case CheckInStatus.completed.rawValue:
            return Color(red: 236 / 255, green: 253 / 255, blue: 245 / 255)
        case CheckInStatus.partial.rawValue:
            return Color(red: 239 / 255, green: 246 / 255, blue: 255 / 255)
        case CheckInStatus.rest.rawValue:
            return Color(red: 238 / 255, green: 241 / 255, blue: 247 / 255)
        default:
            return Color(red: 245 / 255, green: 242 / 255, blue: 235 / 255)
        }
    }

    private func capsuleInk(_ status: String) -> Color {
        switch status {
        case CheckInStatus.completed.rawValue:
            return Color(red: 20 / 255, green: 115 / 255, blue: 63 / 255)
        case CheckInStatus.partial.rawValue:
            return Color(red: 33 / 255, green: 90 / 255, blue: 204 / 255)
        case CheckInStatus.rest.rawValue:
            return Color(red: 91 / 255, green: 107 / 255, blue: 140 / 255)
        default:
            return Color(red: 102 / 255, green: 111 / 255, blue: 128 / 255)
        }
    }
}
