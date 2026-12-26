import Algorithms
import Domain
import SwiftUI
import Wire

public struct ActivityHistoryView: View {
    @Bindable var session: AppSession
    @State private var records: [ActivityRecordDTO] = []
    @State private var selectedTypeId: String?
    @State private var isLoading = true
    @State private var errorMessage: String?
    @State private var selectedRecord: ActivityRecordDTO?
    @State private var editingValue = ""
    @State private var confirmDelete = false
    @State private var mutationMessage: String?
    @State private var outlierToken: String?

    public init(session: AppSession) { self.session = session }

    public var body: some View {
        HStack(alignment: .top, spacing: 20) {
            GrowthSidebar(session: session, selected: .activityHistory)
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text("成长记录").font(DesignTokens.FontToken.planTitle)
                    Text("兴趣运动").font(DesignTokens.FontToken.caption).foregroundStyle(DesignTokens.ColorToken.secondary)
                    Spacer()
                    Text("最近 30 天").font(DesignTokens.FontToken.caption).foregroundStyle(DesignTokens.ColorToken.secondary)
                }
                filterBar
                if let mutationMessage {
                    DCDegradedBanner(mutationMessage)
                }
                content
            }
        }
        .padding(DesignTokens.Space.landscapeMargin)
        .background(DesignTokens.ColorToken.paper.ignoresSafeArea())
        .navigationTitle("兴趣运动")
        .task { await reload() }
        .sheet(item: $selectedRecord) { record in
            recordSheet(record)
        }
    }

    private var filterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack {
                chip("全部", selected: selectedTypeId == nil) {
                    selectedTypeId = nil
                    Task { await reload() }
                }
                ForEach(filterTypes, id: \.id) { type in
                    chip(type.isActive ? type.name : "\(type.name) · 已停用", selected: selectedTypeId == type.id) {
                        selectedTypeId = type.id
                        Task { await reload() }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var content: some View {
        if isLoading && records.isEmpty {
            DCLoadingState("正在读取最近 30 天的记录…")
        } else if let errorMessage, records.isEmpty {
            GrowthLoadError(message: errorMessage) { Task { await reload() } }
        } else if records.isEmpty {
            DCEmptyState(title: "最近 30 天还没有记录", detail: "练完一项后，点「记一下」就能出现在这里")
        } else {
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(records, id: \.id) { record in
                        Button {
                            selectedRecord = record
                            editingValue = record.value.map(String.init) ?? ""
                            confirmDelete = false
                            mutationMessage = nil
                            outlierToken = nil
                        } label: {
                            historyRow(record)
                        }
                        .buttonStyle(.plain)
                        Divider()
                    }
                    Text("点开一条记录可以「改一下」或「删除」。同一天练了几次，会分别列出来。")
                        .font(DesignTokens.FontToken.caption)
                        .foregroundStyle(DesignTokens.ColorToken.secondary)
                        .padding(.top, 12)
                }
            }
        }
    }

    private func historyRow(_ record: ActivityRecordDTO) -> some View {
        let today = session.home?.businessDate ?? BusinessCalendar.businessDate(from: Date())
        return HStack(spacing: 12) {
            Text(ActivityHistoryPolicy.dateCaption(record.businessDate, today: today))
                .font(DesignTokens.FontToken.caption)
                .foregroundStyle(DesignTokens.ColorToken.secondary)
                .frame(width: 120, alignment: .leading)
            ActivityGlyph(
                code: catalog(for: record)?.code ?? "",
                iconKey: catalog(for: record)?.iconKey ?? "",
                symbolSize: 20
            )
            .frame(width: 28, height: 28)
            Text(ActivityHistoryPolicy.displayName(for: record, catalog: catalogList))
                .font(DesignTokens.FontToken.body)
            Text(ActivityHistoryPolicy.scoreCaption(value: record.value, unit: record.unit, metricType: catalog(for: record)?.metricType))
                .font(DesignTokens.FontToken.body)
            if record.isBreakthrough {
                DCBadge("新纪录", tone: .amber)
            }
            Spacer()
            Text(ActivityHistoryPolicy.timeCaption(record.completedAt))
                .foregroundStyle(DesignTokens.ColorToken.secondary)
            Image(systemName: "chevron.right").foregroundStyle(DesignTokens.ColorToken.secondary)
        }
        .padding(.vertical, 14)
        .dcMinTouch()
    }

    private func recordSheet(_ record: ActivityRecordDTO) -> some View {
        let name = ActivityHistoryPolicy.displayName(for: record, catalog: catalogList)
        let score = ActivityHistoryPolicy.scoreCaption(value: record.value, unit: record.unit, metricType: catalog(for: record)?.metricType)
        return VStack(alignment: .leading, spacing: 16) {
            Text(name).font(DesignTokens.FontToken.cardTitle)
            Text("\(score) · \(GrowthDailyDetailPolicy.dateTimeCaption(record.completedAt))")
                .foregroundStyle(DesignTokens.ColorToken.secondary)
            Text("更正时只改成绩，项目、单位和日期保持不变。")
                .font(DesignTokens.FontToken.caption)
                .foregroundStyle(DesignTokens.ColorToken.secondary)
            if catalog(for: record)?.metricType != "completion" {
                TextField("新的成绩", text: $editingValue)
                    .keyboardType(.numberPad)
                    .textFieldStyle(.roundedBorder)
            }
            if let mutationMessage {
                DCDegradedBanner(mutationMessage)
            }
            if outlierToken != nil {
                DCButton("就是这个数", kind: .dad) {
                    Task { await saveCorrection(record, token: outlierToken) }
                }
            } else {
                DCButton("改一下") {
                    Task { await saveCorrection(record, token: nil) }
                }
            }
            if confirmDelete {
                DCDegradedBanner(ActivityHistoryPolicy.deleteConfirmMessage(
                    name: name,
                    score: score,
                    time: GrowthDailyDetailPolicy.dateTimeCaption(record.completedAt)
                ))
                DCButton("确认删除", kind: .secondary) {
                    Task { await delete(record) }
                }
            } else {
                DCButton("删除", kind: .secondary) { confirmDelete = true }
            }
            if ShareCardPolicy.canOfferSingleEntry(
                record: ShareCardPolicy.recordSnapshot(from: record),
                catalog: session.shareCatalog
            ) {
                DCButton(ShareCardPolicy.generateSingleCard, kind: .secondary) {
                    selectedRecord = nil
                    session.presentSingleShareCard(record: record)
                }
                DCButton(ShareCardPolicy.generateDailyCard, kind: .secondary) {
                    selectedRecord = nil
                    session.presentDailyShareCard(date: record.businessDate, records: records.filter { $0.businessDate == record.businessDate })
                }
            }
            DCButton("先不改", kind: .secondary) { selectedRecord = nil }
        }
        .padding(28)
        .presentationDetents([.medium, .large])
    }

    private var catalogList: [ActivityTypeDTO] {
        session.activityTypeCatalog.isEmpty ? session.activityTypes : session.activityTypeCatalog
    }

    private var filterTypes: [ActivityTypeDTO] {
        ActivityTypePolicy.historyFilterTypes(catalogList)
    }

    private func catalog(for record: ActivityRecordDTO) -> ActivityTypeDTO? {
        catalogList.first(where: { $0.id == record.activityTypeId })
    }

    private func chip(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .padding(.horizontal, 14)
            .frame(height: 40)
            .background(selected ? DesignTokens.ColorToken.mustFill : DesignTokens.ColorToken.surface)
            .clipShape(Capsule())
    }

    private func reload() async {
        isLoading = true
        errorMessage = nil
        await session.refreshActivityTypes()
        do {
            records = try await session.loadActivityHistory(activityTypeId: selectedTypeId)
        } catch {
            errorMessage = PairingErrorPolicy.isTransportFailure(error)
                ? "现在连不上，记录还在，请检查网络后再试"
                : "最近 30 天的记录暂时读不出来，请稍后再试"
        }
        isLoading = false
    }

    private func saveCorrection(_ record: ActivityRecordDTO, token: String?) async {
        let metric = catalog(for: record)?.metricType ?? "count"
        let value = metric == "completion" ? nil : Int(editingValue)
        if let message = ActivityRecordPolicy.validate(metricType: metric, value: value) {
            mutationMessage = message
            return
        }
        let result = await session.correctActivityRecord(
            id: record.id,
            version: record.version,
            value: value,
            outlierConfirmToken: token
        )
        if let nextToken = result.1 {
            outlierToken = nextToken
            mutationMessage = result.0
            return
        }
        if let message = result.0 {
            mutationMessage = message
            return
        }
        selectedRecord = nil
        mutationMessage = "记录已经更新"
        await reload()
    }

    private func delete(_ record: ActivityRecordDTO) async {
        if let message = await session.deleteActivityRecord(id: record.id, version: record.version) {
            mutationMessage = message
            return
        }
        selectedRecord = nil
        mutationMessage = "记录已经更新"
        await reload()
    }
}

extension ActivityRecordDTO: Identifiable {}
