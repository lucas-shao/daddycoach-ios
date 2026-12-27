import Domain
import Foundation
import Wire

public enum HomeRecordEditAction: Equatable, Sendable {
    case openEditor(recordId: String)
    case toggleSubrows(activityTypeId: String)
    case blockedPending
}

public enum HomeRecordEditPolicy {
    public static let sheetTitlePrefix = "修改今日记录"
    public static let opensRecordPage = true
    public static let recordPageSaveTitle = "保存修改"
    public static let saveTitle = "保存修改"
    public static let cancelTitle = "取消"
    public static let deleteTitle = "删除这条记录"
    public static let deleteConfirmTitle = "删除这条记录？"
    public static let deleteConfirmMessage = "删除后今天的进度会重新计算。"
    public static let retryTitle = "重试"
    public static let outlierConfirmTitle = "就是这个数"
    public static let conflictCopy = "这条记录刚刚更新过，请刷新后再试"

    public static func sheetTitle(activityName: String) -> String {
        "\(sheetTitlePrefix) · \(activityName)"
    }

    public static func isPending(_ record: ActivityRecordDTO) -> Bool {
        record.id.hasPrefix("local-")
    }

    public static func canEdit(_ record: ActivityRecordDTO) -> Bool {
        !isPending(record)
    }

    public static func actionForMainRow(records: [ActivityRecordDTO]) -> HomeRecordEditAction {
        if records.count > 1 {
            return .toggleSubrows(activityTypeId: records[0].activityTypeId)
        }
        guard let record = records.first else { return .blockedPending }
        if isPending(record) { return .blockedPending }
        return .openEditor(recordId: record.id)
    }

    public static func canSave(originalValue: Int?, newValue: Int?, metricType: String) -> Bool {
        if metricType == MetricType.completion.rawValue { return false }
        guard let newValue else { return false }
        if newValue == originalValue { return false }
        return ActivityRecordPolicy.validate(metricType: metricType, value: newValue) == nil
    }

    public static func isSameBusinessDay(recordDate: BusinessDate, today: BusinessDate, now: Date = Date()) -> Bool {
        let current = BusinessCalendar.businessDate(from: now)
        return recordDate == today && today == current
    }

    public static func shouldQueueOfflineEdit() -> Bool { false }

    public static func shouldCelebrateAfterEdit() -> Bool { false }

    public static func shouldOpenShareCardAfterEdit() -> Bool { false }

    public static func nextIdempotencyKey(previous: String?, outlierConfirmed: Bool) -> String {
        if outlierConfirmed { return UUID().uuidString }
        if let previous, !previous.isEmpty { return previous }
        return UUID().uuidString
    }

    public static func shouldInvalidateBreakthroughCache() -> Bool { true }

    public static func mergedTotal(records: [ActivityRecordDTO]) -> Int {
        records.compactMap(\.value).reduce(0, +)
    }

    public static func showsBreakthrough(records: [ActivityRecordDTO]) -> Bool {
        records.contains { $0.isBreakthrough && !isPending($0) }
    }
}
