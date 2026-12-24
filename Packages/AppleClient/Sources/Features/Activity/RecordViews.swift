import Algorithms
import Domain
import SwiftUI
import Wire

public struct RecordPickerView: View {
    @Bindable var session: AppSession

    public init(session: AppSession) { self.session = session }

    public var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("记一下 · 兴趣与运动")
                .font(DesignTokens.FontToken.planTitle)
            Text("想记哪一项？计划外多练的也可以记，不会影响今天的进度")
                .font(DesignTokens.FontToken.caption)
                .foregroundStyle(DesignTokens.ColorToken.secondary)
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 16) {
                ForEach(displayTypes, id: \.id) { type in
                    Button {
                        session.navigate(.recordActivity(activityTypeId: type.id, planItemId: nil, source: .extra))
                    } label: {
                        VStack(spacing: 10) {
                            Image(systemName: icon(for: type.code))
                                .font(.system(size: 32))
                                .foregroundStyle(DesignTokens.ColorToken.dad)
                            Text(type.name).font(DesignTokens.FontToken.body).foregroundStyle(DesignTokens.ColorToken.ink)
                            Text(subtitle(for: type))
                                .font(DesignTokens.FontToken.caption)
                                .foregroundStyle(DesignTokens.ColorToken.secondary)
                        }
                        .frame(maxWidth: .infinity, minHeight: 140)
                        .background(DesignTokens.ColorToken.surface)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .dcMinTouch()
                }
            }
            HStack {
                Button("＋ 我的项目") { session.navigate(.activityTypeManage) }
                    .dcMinTouch()
                Spacer()
                Text("今天已记录：钢琴 25 分钟")
                    .font(DesignTokens.FontToken.caption)
                    .foregroundStyle(DesignTokens.ColorToken.secondary)
                    .opacity(session.home?.plan.mandatory.contains(where: { $0.code == "piano" && $0.status == "completed" }) == true ? 1 : 0)
            }
        }
        .padding(DesignTokens.Space.landscapeMargin)
        .background(DesignTokens.ColorToken.paper.ignoresSafeArea())
        .task { await session.refreshActivityTypes() }
        .navigationTitle("记一下")
    }

    private var displayTypes: [ActivityTypeDTO] {
        let items = session.activityTypes.filter { $0.code != "math" && $0.code != "english" }
        return items.isEmpty ? session.activityTypes : items
    }

    private func subtitle(for type: ActivityTypeDTO) -> String {
        type.metricType == "count" ? "记连续跳了多少个" : "记练习了多少分钟"
    }

    private func icon(for code: String) -> String {
        switch code {
        case "piano": return "pianokeys"
        case "dance": return "figure.dance"
        case "rope": return "figure.jumprope"
        case "juggling": return "soccerball"
        default: return "star"
        }
    }
}

public struct RecordActivityView: View {
    @Bindable var session: AppSession
    let activityTypeId: String
    let planItemId: String?
    let source: RecordSource
    @State private var digits = "0"

    public init(session: AppSession, activityTypeId: String, planItemId: String?, source: RecordSource) {
        self.session = session
        self.activityTypeId = activityTypeId
        self.planItemId = planItemId
        self.source = source
    }

    public var body: some View {
        HStack(alignment: .top, spacing: 24) {
            DCCard {
                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        Text(type?.name ?? "记录")
                            .font(DesignTokens.FontToken.cardTitle)
                        Spacer()
                        if source == .optional {
                            DCBadge("今日选择", tone: .choice)
                        }
                    }
                    Text(type?.metricType == "count" ? "记一次连续练习的个数" : "记一次连续练习的时长")
                        .foregroundStyle(DesignTokens.ColorToken.secondary)
                    Text(type?.metricType == "count" ? "这次连续做了多少？" : "这次连续练习了多久？")
                        .font(DesignTokens.FontToken.caption)
                    HStack(alignment: .firstTextBaseline) {
                        Text(digits)
                            .font(DesignTokens.FontToken.pbNumber)
                            .foregroundStyle(DesignTokens.ColorToken.ink)
                        Text(unit)
                            .font(DesignTokens.FontToken.cardTitle)
                    }
                    if type?.metricType != "count" {
                        HStack {
                            ForEach([5, 10, 15, 20, 30], id: \.self) { item in
                                Button("\(item) 分钟") { digits = String(item) }
                                    .padding(.horizontal, 12)
                                    .frame(height: 40)
                                    .background(DesignTokens.ColorToken.paperSoft)
                                    .clipShape(Capsule())
                            }
                        }
                    } else {
                        HStack {
                            Button("-") { adjust(-1) }.dcMinTouch()
                            Button("+") { adjust(1) }.dcMinTouch()
                        }
                    }
                    HStack {
                        metric("上次记录", "—")
                        metric("我的最好成绩", "—")
                        metric("完成时间", "今天")
                    }
                    if let hint = session.lastActivityHint {
                        DCDegradedBanner(hint)
                    }
                }
            }
            DCCard {
                VStack(spacing: 12) {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3), spacing: 10) {
                        ForEach(["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"], id: \.self) { key in
                            Button(key) { append(key) }
                                .font(.system(size: 24, weight: .semibold))
                                .frame(maxWidth: .infinity, minHeight: 56)
                                .background(DesignTokens.ColorToken.paperSoft)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                    }
                    Button {
                        if digits.count > 1 { digits.removeLast() } else { digits = "0" }
                    } label: {
                        Image(systemName: "delete.left")
                            .frame(maxWidth: .infinity, minHeight: 48)
                    }
                    DCButton("记好啦", kind: .dad) {
                        Task {
                            await session.submitActivityRecord(
                                activityTypeId: activityTypeId,
                                value: Int(digits),
                                planItemId: planItemId,
                                metricType: type?.metricType ?? "minutes"
                            )
                        }
                    }
                }
            }
            .frame(maxWidth: 360)
        }
        .padding(DesignTokens.Space.landscapeMargin)
        .background(DesignTokens.ColorToken.paper.ignoresSafeArea())
        .navigationTitle(source == .optional ? "记一下 · \(type?.name ?? "")" : "记一下")
        .task { await session.refreshActivityTypes() }
    }

    private var type: ActivityTypeDTO? {
        session.activityTypes.first(where: { $0.id == activityTypeId || $0.code == activityTypeId })
    }

    private var unit: String {
        ActivityRecordPolicy.unitLabel(metricType: type?.metricType ?? "minutes", unit: type?.unit)
    }

    private func append(_ key: String) {
        if digits == "0" { digits = key } else if digits.count < 5 { digits.append(key) }
    }

    private func adjust(_ delta: Int) {
        let next = max(0, (Int(digits) ?? 0) + delta)
        digits = String(next)
    }

    private func metric(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading) {
            Text(title).font(DesignTokens.FontToken.caption).foregroundStyle(DesignTokens.ColorToken.secondary)
            Text(value).font(DesignTokens.FontToken.body)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
