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
                EmptyView()
            }
            Text("想记哪一项？计划外多练的也可以记，不会影响今天的进度")
                .font(DesignTokens.FontToken.caption)
                .foregroundStyle(DesignTokens.ColorToken.secondary)
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 16) {
                ForEach(displayTypes, id: \.id) { type in
                    Button {
                        session.navigate(.recordActivity(activityTypeId: ActivityTypeIdentity.navigationId(for: type), planItemId: nil, source: .extra))
                    } label: {
                        VStack(spacing: 10) {
                            ActivityGlyph(code: type.code, iconKey: type.iconKey, symbolSize: 32)
                                .frame(width: 40, height: 40)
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
                    .accessibilityIdentifier("record.picker.\(ActivityTypeIdentity.listIdentity(for: type))")
                    .accessibilityLabel(type.name)
                }
            }
            HStack {
                Button("＋ 我的项目") { session.navigate(.activityTypeManage) }
                    .dcMinTouch()
                Spacer()
            }
        }
        .padding(DesignTokens.Space.landscapeMargin)
        .background(DesignTokens.ColorToken.paper.ignoresSafeArea())
        .task {
            await session.refreshActivityTypes()
            await session.refreshTodayActivityRecords()
        }
        .navigationTitle("记一下")
        .accessibilityIdentifier("record.picker")
    }

    private var displayTypes: [ActivityTypeDTO] {
        ActivityTypePolicy.recordableTypes(session.activityTypes)
    }
}

public struct RecordActivityView: View {
    @Bindable var session: AppSession
    let activityTypeId: String
    let planItemId: String?
    let source: RecordSource
    let editingRecordId: String?
    @State private var digits = "0"
    @State private var lastCaption = RecordPresentationPolicy.emptyMetricCopy
    @State private var bestCaption: String?
    @State private var metricsError: String?
    @State private var metricsLoading = false
    @State private var mutationMessage: String?
    @State private var outlierToken: String?
    @State private var idempotencyKey = UUID().uuidString
    @State private var confirmDelete = false
    @State private var isSavingEdit = false
    @State private var didPrefill = false

    public init(
        session: AppSession,
        activityTypeId: String,
        planItemId: String?,
        source: RecordSource,
        editingRecordId: String? = nil
    ) {
        self.session = session
        self.activityTypeId = activityTypeId
        self.planItemId = planItemId
        self.source = source
        self.editingRecordId = editingRecordId
    }

    public var body: some View {
        HStack(alignment: .top, spacing: 24) {
            DCCard {
                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        Text(type?.name ?? editingRecord?.name ?? "记录")
                            .font(DesignTokens.FontToken.cardTitle)
                        Spacer()
                    }
                    Text(isEditing ? "改一下这次记下的成绩" : (type?.metricType == "count" ? "记一次连续练习的个数" : "记一次连续练习的时长"))
                        .foregroundStyle(DesignTokens.ColorToken.secondary)
                    Text(type?.metricType == "count" ? "这次连续做了多少？" : "这次连续练习了多久？")
                        .font(DesignTokens.FontToken.caption)
                    HStack(alignment: .firstTextBaseline) {
                        Text(digits)
                            .font(DesignTokens.FontToken.pbNumber)
                            .foregroundStyle(DesignTokens.ColorToken.ink)
                            .accessibilityIdentifier("record.value")
                        Text(unit)
                            .font(DesignTokens.FontToken.cardTitle)
                    }
                    if type?.metricType != "count" && type?.metricType != "completion" {
                        HStack {
                            ForEach([5, 10, 15, 20, 30], id: \.self) { item in
                                Button("\(item) 分钟") { digits = String(item) }
                                    .padding(.horizontal, 12)
                                    .frame(height: 40)
                                    .background(DesignTokens.ColorToken.paperSoft)
                                    .clipShape(Capsule())
                                    .accessibilityIdentifier("record.minutes.\(item)")
                            }
                        }
                    } else if type?.metricType == "count" {
                        HStack {
                            Button("-") { adjust(-1) }.dcMinTouch()
                            Button("+") { adjust(1) }.dcMinTouch()
                        }
                    }
                    metricsRow
                    if let hint = session.lastActivityHint {
                        DCDegradedBanner(hint)
                    }
                    if let mutationMessage {
                        DCDegradedBanner(mutationMessage)
                    }
                    if isEditing {
                        editActions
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
                                .accessibilityIdentifier("record.key.\(key)")
                        }
                    }
                    Button {
                        if digits.count > 1 { digits.removeLast() } else { digits = "0" }
                    } label: {
                        Image(systemName: "delete.left")
                            .frame(maxWidth: .infinity, minHeight: 48)
                    }
                    .accessibilityLabel("删除一位")
                    .accessibilityIdentifier("record.key.delete")
                    if isEditing {
                        if outlierToken != nil {
                            DCButton(HomeRecordEditPolicy.outlierConfirmTitle, kind: .dad, enabled: !isSavingEdit) {
                                Task { await saveEdit(confirmingOutlier: true) }
                            }
                        } else {
                            DCButton(session.isSavingActivity || isSavingEdit ? "正在保存…" : HomeRecordEditPolicy.recordPageSaveTitle, kind: .dad, enabled: canSaveEdit && !isSavingEdit) {
                                Task { await saveEdit() }
                            }
                            .accessibilityIdentifier("record.edit.save")
                        }
                    } else {
                        DCButton(session.isSavingActivity ? "正在记下…" : "记好啦", kind: .dad, enabled: !session.isSavingActivity) {
                            Task {
                                await session.submitActivityRecord(
                                    activityTypeId: resolvedTypeId,
                                    value: type?.metricType == "completion" ? nil : Int(digits),
                                    planItemId: planItemId,
                                    metricType: type?.metricType ?? "minutes"
                                )
                                applyCachedMetrics()
                            }
                        }
                    }
                }
            }
            .frame(maxWidth: 360)
        }
        .padding(DesignTokens.Space.landscapeMargin)
        .background(DesignTokens.ColorToken.paper.ignoresSafeArea())
        .navigationTitle("记一下")
        .accessibilityIdentifier(isEditing ? "record.edit.page" : "record.page")
        .task(id: editingRecordId ?? activityTypeId) {
            await session.prepareRecordActivityLoad(isEditing: isEditing, editingRecordId: editingRecordId)
            prefillIfNeeded()
            await reloadMetrics()
        }
    }

    @ViewBuilder
    private var editActions: some View {
        if confirmDelete {
            DCDegradedBanner("\(HomeRecordEditPolicy.deleteConfirmTitle)\n\(HomeRecordEditPolicy.deleteConfirmMessage)")
            HStack {
                Button("删除") {
                    Task { await deleteEdit() }
                }
                .foregroundStyle(DesignTokens.ColorToken.amberInk)
                .dcMinTouch()
                .accessibilityIdentifier("record.edit.delete.confirm")
                Button("取消") { confirmDelete = false }
                    .dcMinTouch()
            }
        } else {
            Button(HomeRecordEditPolicy.deleteTitle) { confirmDelete = true }
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(DesignTokens.ColorToken.amberInk)
                .dcMinTouch()
                .accessibilityIdentifier("record.edit.delete")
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
                metric("完成时间", RecordPresentationPolicy.footerCompletedAtCopy)
            }
        }
    }

    private var isEditing: Bool { editingRecordId != nil }

    private var editingRecord: ActivityRecordDTO? {
        guard let editingRecordId else { return nil }
        return session.homeRecord(id: editingRecordId)
    }

    private var type: ActivityTypeDTO? {
        let raw = editingRecord?.activityTypeId ?? activityTypeId
        return ActivityTypeIdentity.catalogEntry(matching: raw, in: session.activityTypes)
            ?? ActivityTypeIdentity.catalogEntry(matching: raw, in: session.activityTypeCatalog)
    }

    private var resolvedTypeId: String {
        let raw = editingRecord?.activityTypeId ?? activityTypeId
        let catalog = session.activityTypeCatalog.isEmpty ? session.activityTypes : session.activityTypeCatalog
        return ActivityTypeIdentity.resolvedServerId(raw: type?.id.isEmpty == false ? (type?.id ?? raw) : raw, catalog: catalog)
            ?? ActivityTypeIdentity.resolvedServerId(raw: raw, catalog: catalog)
            ?? raw
    }

    private var unit: String {
        let display = ActivityMetricDisplayPolicy.resolvedDisplay(
            payloadUnit: editingRecord?.unit,
            payloadMetricType: editingRecord?.metricType,
            catalogUnit: type?.unit,
            catalogMetricType: type?.metricType
        )
        return ActivityRecordPolicy.unitLabel(metricType: display.metricType ?? "minutes", unit: display.unit)
    }

    private var parsedValue: Int? { Int(digits) }

    private var canSaveEdit: Bool {
        HomeRecordEditPolicy.canSave(
            originalValue: editingRecord?.value,
            newValue: parsedValue,
            metricType: type?.metricType ?? "minutes"
        )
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

    private func prefillIfNeeded() {
        guard isEditing, !didPrefill, let record = editingRecord else { return }
        digits = record.value.map(String.init) ?? "0"
        didPrefill = true
    }

    private func saveEdit(confirmingOutlier: Bool = false) async {
        guard let record = editingRecord else {
            mutationMessage = "这条记录已经不在了，列表会重新读取"
            return
        }
        if let message = ActivityRecordPolicy.validate(metricType: type?.metricType ?? "minutes", value: parsedValue) {
            mutationMessage = message
            return
        }
        isSavingEdit = true
        defer { isSavingEdit = false }
        if confirmingOutlier {
            idempotencyKey = HomeRecordEditPolicy.nextIdempotencyKey(previous: idempotencyKey, outlierConfirmed: true)
        }
        let result = await session.saveHomeRecordEdit(
            record: record,
            value: parsedValue,
            outlierConfirmToken: confirmingOutlier ? outlierToken : nil,
            idempotencyKey: idempotencyKey
        )
        if let token = result.outlierToken {
            outlierToken = token
            mutationMessage = result.message
            return
        }
        if let message = result.message {
            mutationMessage = message
            return
        }
        mutationMessage = nil
    }

    private func deleteEdit() async {
        guard let record = editingRecord else {
            mutationMessage = "这条记录已经不在了，列表会重新读取"
            return
        }
        if let message = await session.deleteHomeRecord(record) {
            mutationMessage = message
            confirmDelete = false
        }
    }

    private func applyCachedMetrics() {
        guard let snapshot = session.cachedOrDerivedRecordMetrics(activityTypeId: resolvedTypeId) else { return }
        lastCaption = snapshot.lastCaption
        bestCaption = snapshot.bestCaption
        metricsLoading = false
        metricsError = nil
    }

    private func reloadMetrics() async {
        metricsError = nil
        if let snapshot = session.cachedOrDerivedRecordMetrics(activityTypeId: resolvedTypeId) {
            lastCaption = snapshot.lastCaption
            bestCaption = snapshot.bestCaption
            metricsLoading = false
        } else {
            metricsLoading = true
            lastCaption = RecordPresentationPolicy.emptyMetricCopy
            bestCaption = type?.pbEnabled == false ? nil : RecordPresentationPolicy.emptyMetricCopy
        }
        do {
            let snapshot = try await session.loadRecordMetrics(activityTypeId: resolvedTypeId)
            lastCaption = snapshot.lastCaption
            bestCaption = snapshot.bestCaption
            metricsError = nil
        } catch {
            if session.cachedOrDerivedRecordMetrics(activityTypeId: resolvedTypeId) == nil {
                metricsError = "上次记录暂时读不出来，请再试一次"
            }
        }
        metricsLoading = false
    }
}
