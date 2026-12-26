import Algorithms
import Domain
import SwiftUI
import Wire

public struct HomeRecordEditSheet: View {
    @Bindable var session: AppSession
    let recordId: String
    @State private var editingValue = ""
    @State private var confirmDelete = false
    @State private var mutationMessage: String?
    @State private var outlierToken: String?
    @State private var idempotencyKey = UUID().uuidString
    @State private var isSaving = false

    public init(session: AppSession, recordId: String) {
        self.session = session
        self.recordId = recordId
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text(HomeRecordEditPolicy.sheetTitle(activityName: activityName))
                    .font(DesignTokens.FontToken.cardTitle)
                    .accessibilityIdentifier("home.recordEdit.title")
                Spacer()
                Button(HomeRecordEditPolicy.cancelTitle) { session.overlay = nil }
                    .dcMinTouch()
                    .accessibilityIdentifier("home.recordEdit.cancel")
            }
            if let record {
                Text(currentScore(record))
                    .foregroundStyle(DesignTokens.ColorToken.secondary)
                if metricType != "completion" {
                    HStack {
                        TextField("这次的成绩", text: $editingValue)
                            .keyboardType(.numberPad)
                            .textFieldStyle(.roundedBorder)
                            .accessibilityIdentifier("home.recordEdit.value")
                        Text(unitLabel)
                            .foregroundStyle(DesignTokens.ColorToken.secondary)
                    }
                }
                if let mutationMessage {
                    DCDegradedBanner(mutationMessage)
                    HStack {
                        DCButton(HomeRecordEditPolicy.retryTitle, kind: .dad) {
                            Task { await save(record) }
                        }
                        DCButton(HomeRecordEditPolicy.cancelTitle, kind: .secondary) {
                            session.overlay = nil
                        }
                    }
                }
                if outlierToken != nil {
                    DCButton(HomeRecordEditPolicy.outlierConfirmTitle, kind: .dad) {
                        Task { await save(record, confirmingOutlier: true) }
                    }
                } else {
                    DCButton(HomeRecordEditPolicy.saveTitle, kind: .dad, enabled: canSave && !isSaving) {
                        Task { await save(record) }
                    }
                    .accessibilityIdentifier("home.recordEdit.save")
                }
                if confirmDelete {
                    DCDegradedBanner("\(HomeRecordEditPolicy.deleteConfirmTitle)\n\(HomeRecordEditPolicy.deleteConfirmMessage)")
                    HStack {
                        Button("删除") {
                            Task { await delete(record) }
                        }
                        .foregroundStyle(DesignTokens.ColorToken.amberInk)
                        .dcMinTouch()
                        Button("取消") { confirmDelete = false }
                            .dcMinTouch()
                    }
                } else {
                    Button(HomeRecordEditPolicy.deleteTitle) { confirmDelete = true }
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(DesignTokens.ColorToken.amberInk)
                        .dcMinTouch()
                        .accessibilityIdentifier("home.recordEdit.delete")
                }
            } else {
                DCDegradedBanner("这条记录已经不在了，列表会重新读取")
                DCButton("知道了", kind: .secondary) { session.overlay = nil }
            }
        }
        .padding(28)
        .presentationDetents([.medium, .large])
        .onAppear {
            if let record {
                editingValue = record.value.map(String.init) ?? ""
            }
        }
    }

    private var record: ActivityRecordDTO? {
        session.homeRecord(id: recordId)
    }

    private var type: ActivityTypeDTO? {
        guard let record else { return nil }
        return session.homeCatalog.first(where: { $0.id == record.activityTypeId })
    }

    private var activityName: String {
        if let record {
            return ActivityHistoryPolicy.displayName(for: record, catalog: session.homeCatalog)
        }
        return "记录"
    }

    private var metricType: String {
        type?.metricType ?? "minutes"
    }

    private var unitLabel: String {
        ActivityRecordPolicy.unitLabel(metricType: metricType, unit: type?.unit ?? record?.unit)
    }

    private var parsedValue: Int? {
        Int(editingValue)
    }

    private var canSave: Bool {
        HomeRecordEditPolicy.canSave(originalValue: record?.value, newValue: parsedValue, metricType: metricType)
    }

    private func currentScore(_ record: ActivityRecordDTO) -> String {
        RecordPresentationPolicy.scoreText(value: record.value, unit: record.unit, metricType: metricType)
    }

    private func save(_ record: ActivityRecordDTO, confirmingOutlier: Bool = false) async {
        if let message = ActivityRecordPolicy.validate(metricType: metricType, value: parsedValue) {
            mutationMessage = message
            return
        }
        isSaving = true
        defer { isSaving = false }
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

    private func delete(_ record: ActivityRecordDTO) async {
        if let message = await session.deleteHomeRecord(record) {
            mutationMessage = message
            confirmDelete = false
        }
    }
}
