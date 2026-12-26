import Algorithms
import Domain
import SwiftUI
import Wire

public struct WeeklyPlanView: View {
    @Bindable var session: AppSession
    @State private var showingNextWeek = true
    @State private var poolIsOptional = true
    @State private var selectedDayISO: String?
    @State private var draftDays: [BusinessDate: [DraftPlanItem]] = [:]
    @State private var planMessage: String?
    @State private var blankWeekPrefillApplied = false

    public init(session: AppSession) {
        self.session = session
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Button { session.path.removeLast() } label: {
                    Image(systemName: "chevron.left").dcMinTouch()
                }
                Text("我的周计划").font(DesignTokens.FontToken.planTitle)
                Spacer()
                Picker("周", selection: $showingNextWeek) {
                    Text("本周").tag(false)
                    Text("下周").tag(true)
                }
                .pickerStyle(.segmented)
                .frame(width: 180)
                DCButton("和上周一样", kind: .secondary) {
                    Task { await copyLastWeek() }
                }
                .frame(width: 160)
                DCButton("安排好啦") {
                    Task { await savePlan() }
                }
                .frame(width: 140)
            }
            if let planMessage {
                DCDegradedBanner(planMessage)
            }
            GeometryReader { proxy in
                if proxy.size.width >= 900 {
                    HStack(alignment: .top, spacing: 12) {
                        ForEach(days, id: \.iso) { day in
                            dayColumn(day)
                        }
                    }
                } else {
                    ScrollView {
                        VStack(spacing: 12) {
                            ForEach(days, id: \.iso) { day in
                                dayColumn(day)
                            }
                        }
                    }
                }
            }
            poolBar
        }
        .padding(DesignTokens.Space.landscapeMargin)
        .background(DesignTokens.ColorToken.paper.ignoresSafeArea())
        .navigationBarHidden(true)
        .task {
            await session.refreshActivityTypes()
            await session.refreshWeeklyPlan(nextWeek: showingNextWeek)
            rebuildDraft()
        }
        .onChange(of: showingNextWeek) { _, next in
            Task {
                blankWeekPrefillApplied = false
                await session.refreshWeeklyPlan(nextWeek: next)
                rebuildDraft()
            }
        }
    }

    private var days: [BusinessDate] {
        if let plan = session.weeklyPlan {
            return plan.days.map(\.businessDate)
        }
        let today = session.bootstrap?.serverBusinessDate ?? BusinessCalendar.businessDate(from: Date())
        let start = showingNextWeek
            ? BusinessCalendar.addingDays(7, to: BusinessCalendar.weekStart(containing: today))
            : BusinessCalendar.weekStart(containing: today)
        return BusinessCalendar.weekDates(starting: start)
    }

    private var selectableTypes: [ActivityTypeDTO] {
        ActivityTypePolicy.recordableTypes(session.activityTypes)
    }

    private func dayColumn(_ day: BusinessDate) -> some View {
        let items = draftDays[day] ?? []
        let dto = session.weeklyPlan?.days.first(where: { $0.businessDate == day })
        return VStack(alignment: .leading, spacing: 8) {
            Button {
                selectedDayISO = day.iso
            } label: {
                Text("\(BusinessCalendar.weekdayLabel(day))  \(BusinessCalendar.shortMonthDay(day))")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(selectedDayISO == day.iso ? DesignTokens.ColorToken.mustBlue : DesignTokens.ColorToken.ink)
            }
            .buttonStyle(.plain)
            if items.isEmpty {
                Spacer()
                DCEmptyState(title: "休息日", detail: "")
                Spacer()
            } else {
                ForEach(items) { item in
                    Button {
                        remove(item, from: day)
                    } label: {
                        Text(item.name)
                            .font(DesignTokens.FontToken.caption)
                            .padding(10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(item.requirementType == "MANDATORY" ? DesignTokens.ColorToken.mustFill : DesignTokens.ColorToken.choiceFill)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .disabled(dto?.editable == false)
                }
            }
            Button {
                selectedDayISO = day.iso
            } label: {
                Image(systemName: "plus")
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(style: StrokeStyle(lineWidth: 1, dash: [5]))
                            .foregroundStyle(DesignTokens.ColorToken.stroke)
                    )
            }
            .dcMinTouch()
            Spacer()
            Text(summary(day: day, dto: dto, items: items))
                .font(.system(size: 12))
                .foregroundStyle(DesignTokens.ColorToken.secondary)
        }
        .padding(12)
        .frame(maxWidth: .infinity, minHeight: 420, alignment: .top)
        .background(DesignTokens.ColorToken.surface)
        .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.card, style: .continuous))
    }

    private var poolBar: some View {
        DCCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("项目池").font(DesignTokens.FontToken.cardTitle)
                    Picker("类型", selection: $poolIsOptional) {
                        Text("必打卡").tag(false)
                        Text("选择池").tag(true)
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 220)
                    Spacer()
                    Text("按你的节奏安排就好，想留休息日也可以")
                        .font(DesignTokens.FontToken.caption)
                        .foregroundStyle(DesignTokens.ColorToken.secondary)
                }
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack {
                        ForEach(selectableTypes, id: \.id) { type in
                            Button(type.name) {
                                add(type)
                            }
                            .padding(.horizontal, 14)
                            .frame(height: 48)
                            .background(DesignTokens.ColorToken.paperSoft)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .disabled(!type.isActive)
                        }
                        Button("＋ 我的项目") { session.navigate(.activityTypeManage) }
                            .dcMinTouch()
                    }
                }
            }
        }
    }

    private func summary(day: BusinessDate, dto: WeeklyPlanDayDTO?, items: [DraftPlanItem]) -> String {
        if items.isEmpty { return "休息日" }
        let mandatory = items.filter { $0.requirementType == "MANDATORY" }.count
        let pool = items.filter { $0.requirementType != "MANDATORY" }.count
        let draw = dto?.expectedDrawCount ?? (pool == 0 ? 0 : 1)
        return "必打卡 \(mandatory) 项\n池中 \(pool) 选 \(draw)"
    }

    private func add(_ type: ActivityTypeDTO) {
        guard type.isActive else {
            planMessage = "停用的项目不能再排进计划"
            return
        }
        let day = days.first(where: { $0.iso == selectedDayISO }) ?? days.first
        guard let day else { return }
        var items = draftDays[day] ?? []
        guard let serverId = ActivityTypeIdentity.resolvedServerId(raw: type.id.isEmpty ? type.code : type.id, catalog: selectableTypes) else {
            planMessage = ProductCopy.missingActivityTypeId
            return
        }
        if items.contains(where: { $0.activityTypeId == serverId }) { return }
        items.append(
            DraftPlanItem(
                activityTypeId: serverId,
                name: type.name,
                requirementType: poolIsOptional ? "OPTIONAL_POOL" : "MANDATORY"
            )
        )
        draftDays[day] = items
        blankWeekPrefillApplied = true
        planMessage = nil
    }

    private func remove(_ item: DraftPlanItem, from day: BusinessDate) {
        draftDays[day] = (draftDays[day] ?? []).filter { $0.id != item.id }
        blankWeekPrefillApplied = true
    }

    private func rebuildDraft() {
        var next: [BusinessDate: [WeeklyPlanDraftItem]] = [:]
        let planDays = session.weeklyPlan?.days ?? []
        for day in planDays {
            let visible = ActivityVisibilityPolicy.visibleWeeklyItems(day.items)
            next[day.businessDate] = visible.map {
                WeeklyPlanDraftItem(activityTypeId: $0.activityTypeId, name: $0.name, requirementType: $0.requirementType)
            }
        }
        let prefilled = WeeklyPlanDraftPolicy.applyingBlankWeekPrefill(
            days: planDays,
            draft: next,
            catalog: selectableTypes,
            alreadyApplied: blankWeekPrefillApplied
        )
        blankWeekPrefillApplied = prefilled.applied
        draftDays = prefilled.draft.mapValues { items in
            items.map { DraftPlanItem(activityTypeId: $0.activityTypeId, name: $0.name, requirementType: $0.requirementType) }
        }
        selectedDayISO = selectedDayISO ?? days.first?.iso
    }

    private func copyLastWeek() async {
        guard let weekStart = session.weeklyPlan?.weekStart ?? days.first else { return }
        if let preview = await session.copyWeeklyPlanPreview(weekStart: weekStart) {
            var next: [BusinessDate: [DraftPlanItem]] = [:]
            let catalog = selectableTypes
            for day in preview.days {
                next[day.businessDate] = day.items.compactMap { item in
                    guard let type = catalog.first(where: { $0.id == item.activityTypeId }) else { return nil }
                    return DraftPlanItem(activityTypeId: type.id, name: type.name, requirementType: item.requirementType)
                }
            }
            draftDays = next
            blankWeekPrefillApplied = true
            planMessage = preview.skippedInactiveCount > 0 ? "已经跳过停用或失效的项目" : "已按上周安排填好，确认后点「安排好啦」"
        }
    }

    private func savePlan() async {
        guard let plan = session.weeklyPlan else {
            planMessage = "周计划暂时读不到，草稿还在"
            return
        }
        let payload = days.map { day in
            PutWeeklyPlanDay(
                businessDate: day,
                items: (draftDays[day] ?? []).map {
                    PutWeeklyPlanItem(activityTypeId: $0.activityTypeId, requirementType: $0.requirementType)
                }
            )
        }
        if let message = await session.saveWeeklyPlan(weekStart: plan.weekStart, version: plan.version, days: payload) {
            planMessage = message
            await session.refreshActivityTypes()
            rebuildDraft()
            return
        }
        planMessage = "这一周已经安排好啦"
        rebuildDraft()
    }
}

private struct DraftPlanItem: Identifiable, Hashable {
    var activityTypeId: String
    var name: String
    var requirementType: String
    var id: String { "\(activityTypeId)-\(requirementType)" }
}
