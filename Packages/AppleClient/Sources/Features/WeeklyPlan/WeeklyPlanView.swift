import Domain
import SwiftUI
import Wire

public struct WeeklyPlanView: View {
    @Bindable var session: AppSession
    @State private var showingNextWeek = true
    @State private var poolIsOptional = true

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
                    session.banner = "复用上周会先预览，确认后再写入草稿"
                }
                .frame(width: 160)
                DCButton("安排好啦") {
                    session.banner = "整周提交会带版本号，冲突时保留草稿"
                }
                .frame(width: 140)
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
        .task { await session.refreshWeeklyPlan(nextWeek: showingNextWeek) }
        .onChange(of: showingNextWeek) { _, next in
            Task { await session.refreshWeeklyPlan(nextWeek: next) }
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

    private func dayColumn(_ day: BusinessDate) -> some View {
        let dto = session.weeklyPlan?.days.first(where: { $0.businessDate == day })
        return VStack(alignment: .leading, spacing: 8) {
            Text("\(BusinessCalendar.weekdayLabel(day))  \(BusinessCalendar.shortMonthDay(day))")
                .font(.system(size: 16, weight: .semibold))
            if dto?.isRestDay == true || (dto?.items.isEmpty ?? false) && session.weeklyPlan != nil {
                Spacer()
                DCEmptyState(title: "休息日", detail: "")
                Spacer()
            } else {
                ForEach(dto?.items ?? [], id: \.id) { item in
                    Text(item.name)
                        .font(DesignTokens.FontToken.caption)
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(item.requirementType == "MANDATORY" ? DesignTokens.ColorToken.mustFill : DesignTokens.ColorToken.choiceFill)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
            }
            Button {
                session.navigate(.activityTypeManage)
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
            Text(summary(dto))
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
                HStack {
                    ForEach(["钢琴", "舞蹈", "跳绳", "颠球", "数学", "英文"], id: \.self) { name in
                        Text(name)
                            .padding(.horizontal, 14)
                            .frame(height: 48)
                            .background(DesignTokens.ColorToken.paperSoft)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    Button("＋ 我的项目") { session.navigate(.activityTypeManage) }
                        .dcMinTouch()
                }
            }
        }
    }

    private func summary(_ day: WeeklyPlanDayDTO?) -> String {
        guard let day else { return "还没有安排" }
        if day.isRestDay { return "休息日" }
        return "必打卡 \(day.mandatoryCount) 项\n池中 \(day.poolCount) 选 \(day.expectedDrawCount)"
    }
}
