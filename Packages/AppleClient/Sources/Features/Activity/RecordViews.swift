import Algorithms
import Domain
import SwiftUI
import Wire

public struct RecordPickerView: View {
    @Bindable var session: AppSession

    public init(session: AppSession) { self.session = session }

    public var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("记一下 · 兴趣与运动")
                    .font(DesignTokens.FontToken.planTitle)
                Spacer()
                Button(RecordPresentationPolicy.historyEntryTitle) {
                    session.navigate(.activityHistory)
                }
                .dcMinTouch()
                .accessibilityIdentifier("record.history.entry")
            }
            Text("想记哪一项？计划外多练的也可以记，不会影响今天的进度")
                .font(DesignTokens.FontToken.caption)
                .foregroundStyle(DesignTokens.ColorToken.secondary)
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 16) {
                ForEach(displayTypes, id: \.code) { type in
                    Button {
                        session.navigate(.recordActivity(activityTypeId: ActivityTypeIdentity.navigationId(for: type), planItemId: nil, source: .extra))
                    } label: {
                        VStack(spacing: 10) {
                            Image(systemName: ActivityIcon.systemName(code: type.code, iconKey: type.iconKey))
                                .font(.system(size: 32))
                                .foregroundStyle(DesignTokens.ColorToken.dad)
                            Text(type.name).font(DesignTokens.FontToken.body).foregroundStyle(DesignTokens.ColorToken.ink)
                            Text(RecordPresentationPolicy.pickerSubtitle(code: type.code, metricType: type.metricType, unit: type.unit))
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
            }
            todayRecords
        }
        .padding(DesignTokens.Space.landscapeMargin)
        .background(DesignTokens.ColorToken.paper.ignoresSafeArea())
        .task {
            await session.refreshActivityTypes()
            await session.refreshTodayActivityRecords()
        }
        .navigationTitle("记一下")
    }

    private var displayTypes: [ActivityTypeDTO] {
        ActivityTypePolicy.recordableTypes(session.activityTypes)
    }

    private var todayRecords: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("今天已记录")
                .font(DesignTokens.FontToken.cardTitle)
            if session.mergedTodayRecords().isEmpty {
                Text(RecordPresentationPolicy.emptyTodayCopy)
                    .font(DesignTokens.FontToken.caption)
                    .foregroundStyle(DesignTokens.ColorToken.secondary)
            } else {
                let records = session.mergedTodayRecords()
                let snapshots = records.map { ShareCardPolicy.recordSnapshot(from: $0, confirmation: session.confirmation(for: $0)) }
                let latestId = ShareCardPolicy.latestRecordId(in: snapshots)
                ForEach(records, id: \.id) { record in
                    HStack {
                        Text(ActivityHistoryPolicy.displayName(for: record, catalog: catalog))
                        Spacer()
                        Text(
                            RecordPresentationPolicy.scoreText(
                                value: record.value,
                                unit: record.unit,
                                metricType: catalog.first(where: { $0.id == record.activityTypeId })?.metricType
                            )
                        )
                        if record.id == latestId {
                            Button("改一下") { session.navigate(.activityHistory) }
                                .font(DesignTokens.FontToken.caption)
                                .dcMinTouch()
                            if let snapshot = snapshots.first(where: { $0.id == record.id }),
                               ShareCardPolicy.showsPersistentShareButton(record: snapshot, latestId: latestId, catalog: session.shareCatalog) {
                                Button(ShareCardPolicy.compactSingleCard) {
                                    session.presentSingleShareCard(record: record, confirmation: session.confirmation(for: record))
                                }
                                .font(.system(size: 16, weight: .bold))
                                .foregroundStyle(DesignTokens.ColorToken.mustBlue)
                                .padding(.horizontal, 12)
                                .frame(minHeight: 48)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .stroke(DesignTokens.ColorToken.dad, lineWidth: 1)
                                )
                                .accessibilityLabel("生成打卡图，\(ActivityHistoryPolicy.displayName(for: record, catalog: catalog)) \(RecordPresentationPolicy.scoreText(value: record.value, unit: record.unit, metricType: catalog.first(where: { $0.id == record.activityTypeId })?.metricType))")
                            }
                        }
                    }
                    .font(DesignTokens.FontToken.body)
                }
            }
        }
    }

    private var catalog: [ActivityTypeDTO] {
        session.activityTypeCatalog.isEmpty ? session.activityTypes : session.activityTypeCatalog
    }
}

public struct RecordActivityView: View {
    @Bindable var session: AppSession
    let activityTypeId: String
    let planItemId: String?
    let source: RecordSource
    @State private var digits = "0"
    @State private var lastCaption = RecordPresentationPolicy.firstRecordCopy
    @State private var bestCaption: String?
    @State private var metricsError: String?
    @State private var metricsLoading = false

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
                    metricsRow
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
                    DCButton(session.isSavingActivity ? "正在记下…" : "记好啦", kind: .dad, enabled: !session.isSavingActivity) {
                        Task {
                            await session.submitActivityRecord(
                                activityTypeId: resolvedTypeId,
                                value: type?.metricType == "completion" ? nil : Int(digits),
                                planItemId: planItemId,
                                metricType: type?.metricType ?? "minutes"
                            )
                            await reloadMetrics()
                        }
                    }
                }
            }
            .frame(maxWidth: 360)
        }
        .padding(DesignTokens.Space.landscapeMargin)
        .background(DesignTokens.ColorToken.paper.ignoresSafeArea())
        .navigationTitle(source == .optional ? "记一下 · \(type?.name ?? "")" : "记一下")
        .task(id: activityTypeId) {
            await session.refreshActivityTypes()
            await reloadMetrics()
        }
    }

    @ViewBuilder
    private var metricsRow: some View {
        if metricsLoading {
            DCLoadingState("正在读取上次记录…")
        } else if let metricsError {
            VStack(alignment: .leading, spacing: 8) {
                DCDegradedBanner(metricsError)
                DCButton("再试一次", kind: .secondary) {
                    Task { await reloadMetrics() }
                }
                .frame(width: 160)
            }
        } else {
            HStack {
                metric("上次记录", lastCaption)
                if let bestCaption {
                    metric("我的最好成绩", bestCaption)
                }
                metric("完成时间", "今天")
            }
        }
    }

    private var type: ActivityTypeDTO? {
        session.activityTypes.first(where: { $0.id == activityTypeId || $0.code == activityTypeId })
            ?? session.activityTypeCatalog.first(where: { $0.id == activityTypeId || $0.code == activityTypeId })
    }

    private var resolvedTypeId: String {
        let catalog = session.activityTypeCatalog.isEmpty ? session.activityTypes : session.activityTypeCatalog
        return ActivityTypeIdentity.resolvedServerId(raw: type?.id.isEmpty == false ? (type?.id ?? activityTypeId) : activityTypeId, catalog: catalog)
            ?? ActivityTypeIdentity.resolvedServerId(raw: activityTypeId, catalog: catalog)
            ?? type?.code
            ?? activityTypeId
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

    private func reloadMetrics() async {
        metricsLoading = true
        metricsError = nil
        lastCaption = RecordPresentationPolicy.firstRecordCopy
        bestCaption = type?.pbEnabled == false ? nil : RecordPresentationPolicy.firstRecordCopy
        do {
            let snapshot = try await session.loadRecordMetrics(activityTypeId: resolvedTypeId)
            lastCaption = snapshot.lastCaption
            bestCaption = snapshot.bestCaption
        } catch {
            metricsError = "上次记录暂时读不出来，请再试一次"
        }
        metricsLoading = false
    }
}
