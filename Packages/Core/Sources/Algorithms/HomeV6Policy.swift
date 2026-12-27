import Domain
import Foundation
import Wire

public struct HomeActivityGroup: Hashable, Sendable {
    public var activityTypeId: String
    public var name: String
    public var records: [ActivityRecordDTO]
    public var totalValue: Int
    public var showsBreakthrough: Bool
    public var hasPendingRecord: Bool

    public init(
        activityTypeId: String,
        name: String,
        records: [ActivityRecordDTO],
        totalValue: Int,
        showsBreakthrough: Bool,
        hasPendingRecord: Bool
    ) {
        self.activityTypeId = activityTypeId
        self.name = name
        self.records = records
        self.totalValue = totalValue
        self.showsBreakthrough = showsBreakthrough
        self.hasPendingRecord = hasPendingRecord
    }

    public var count: Int { records.count }
    public var isMerged: Bool { records.count > 1 }
}

public struct HomeWeekDayDot: Hashable, Sendable {
    public var date: BusinessDate
    public var weekdayLabel: String
    public var checkedIn: Bool
    public var isToday: Bool
    public var isFuture: Bool

    public init(date: BusinessDate, weekdayLabel: String, checkedIn: Bool, isToday: Bool, isFuture: Bool) {
        self.date = date
        self.weekdayLabel = weekdayLabel
        self.checkedIn = checkedIn
        self.isToday = isToday
        self.isFuture = isFuture
    }
}

public enum HomeV6Policy {
    public static let extraPracticeTitle = "额外加练"
    public static let extraPracticeHint = "计划外的新收获"
    public static let extraPracticeAction = "＋ 额外加练"
    public static let todayTitle = "今日打卡"
    public static let goRecord = "去记一下"
    public static let completedLabel = "已完成"
    public static let editLabel = "修改"
    public static let restDayCopy = "今天是休息日，想动一动，可以点『＋ 额外加练』"
    public static let unplannedTitle = "今天还没有安排小计划"
    public static let unplannedDetail = "可以先记下已经做过的事。"
    public static let unplannedAction = "查看我的周计划"
    public static let allCompleteCopy = "今天的小计划都完成啦！"
    public static let generateTodayCard = "生成今日打卡图"
    public static let dadMessageTitle = DadNoteTextPolicy.title
    public static let dadMessageAction = DadNoteTextPolicy.homeAction
    public static let greetingLabel = "爸爸今天想对你说"
    public static let quoteTitle = "每日一诗"
    public static let weekTitle = "本周坚持"
    public static let weekDayLabels = ["一", "二", "三", "四", "五", "六", "日"]
    public static let showsBottomGenerateTodayCard = false
    public static let editSuccessCopy = "已改好啦"
    public static let pendingEditCopy = "这条还在等待同步，同步后再修改"
    public static let saveFailedCopy = "没保存成功，再试一次吧"
    public static let dateRolledCopy = "已经过了今天，请回到首页后再改"
    public static let bannedHomeCopy = ["必打卡", "今日选择", "换一换", "播放留言"]

    public static func showsProgressRing(planState: String?, plannedCount: Int) -> Bool {
        planState == PlanState.planned.rawValue && plannedCount > 0
    }

    public static func progressCaption(completed: Int, planned: Int) -> String {
        PlanItemListPolicy.progressCaption(completed: completed, planned: planned)
    }

    public static func dadMessageText(_ note: DadNoteDTO?) -> String? {
        DadNoteTextPolicy.trimmedContent(note)
    }

    public static func trimmedQuoteField(_ raw: String?) -> String? {
        let trimmed = raw?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? nil : trimmed
    }

    public static func showsQuoteAuthor(_ author: String?) -> Bool {
        trimmedQuoteField(author) != nil
    }

    public static func latestDadTextNote(_ home: HomeDTO?) -> DadNoteDTO? {
        guard let home else { return nil }
        guard DadNoteTextPolicy.showsOnHome(home.latestDadTextNote, today: home.businessDate) else { return nil }
        return home.latestDadTextNote
    }

    public static func groupedRecords(
        _ records: [ActivityRecordDTO],
        catalog: [ActivityTypeDTO]
    ) -> [HomeActivityGroup] {
        let visible = records.filter { !$0.id.isEmpty }
        let grouped = Dictionary(grouping: visible, by: \.activityTypeId)
        return grouped.keys.sorted().compactMap { typeId in
            let items = (grouped[typeId] ?? []).sorted { lhs, rhs in
                if lhs.completedAt != rhs.completedAt { return lhs.completedAt < rhs.completedAt }
                return lhs.id < rhs.id
            }
            guard !items.isEmpty else { return nil }
            let name = items.first.flatMap { record in
                ActivityHistoryPolicy.displayName(for: record, catalog: catalog)
            } ?? catalog.first(where: { $0.id == typeId })?.name ?? "兴趣运动"
            let total = items.compactMap(\.value).reduce(0, +)
            let breakthrough = items.contains { record in
                record.isBreakthrough && !record.id.hasPrefix("local-")
            }
            let pending = items.contains { $0.id.hasPrefix("local-") }
            return HomeActivityGroup(
                activityTypeId: typeId,
                name: name,
                records: items,
                totalValue: total,
                showsBreakthrough: breakthrough,
                hasPendingRecord: pending
            )
        }
    }

    public static func records(for activityTypeId: String, in records: [ActivityRecordDTO]) -> [ActivityRecordDTO] {
        records
            .filter { $0.activityTypeId == activityTypeId }
            .sorted { lhs, rhs in
                if lhs.completedAt != rhs.completedAt { return lhs.completedAt < rhs.completedAt }
                return lhs.id < rhs.id
            }
    }

    public static func extraPracticeGroups(
        records: [ActivityRecordDTO],
        planItems: [HomePlanItemDTO],
        catalog: [ActivityTypeDTO]
    ) -> [HomeActivityGroup] {
        let plannedIds = Set(planItems.map(\.activityTypeId))
        let extras = records.filter { !plannedIds.contains($0.activityTypeId) }
        return groupedRecords(extras, catalog: catalog)
    }

    public static func scoreCaption(
        group: HomeActivityGroup,
        unit: String?,
        metricType: String?
    ) -> String {
        if metricType == MetricType.completion.rawValue {
            return group.isMerged ? "共 \(group.count) 次" : "已完成"
        }
        let display = ActivityMetricDisplayPolicy.resolvedDisplay(
            payloadUnit: unit ?? group.records.first?.unit,
            payloadMetricType: metricType ?? group.records.first?.metricType,
            catalogUnit: group.records.first?.unit,
            catalogMetricType: group.records.first?.metricType
        )
        let resolvedUnit = display.unit ?? ""
        if display.metricType == MetricType.completion.rawValue {
            return group.isMerged ? "共 \(group.count) 次" : "已完成"
        }
        if group.isMerged {
            if resolvedUnit.isEmpty { return "共 \(group.totalValue)" }
            return "共 \(group.totalValue) \(resolvedUnit)"
        }
        guard let value = group.records.first?.value else { return "已完成" }
        if resolvedUnit.isEmpty { return "\(value)" }
        return "\(value) \(resolvedUnit)"
    }

    public static func countCapsule(_ count: Int) -> String? {
        count > 1 ? "今日 \(count) 次" : nil
    }

    public static func weekDots(
        today: BusinessDate,
        days: [CheckInMonthDayDTO]
    ) -> [HomeWeekDayDot] {
        let start = BusinessCalendar.weekStart(containing: today)
        let byDate = Dictionary(uniqueKeysWithValues: days.map { ($0.businessDate.iso, $0) })
        return BusinessCalendar.weekDates(starting: start).map { date in
            let status = byDate[date.iso]?.status
            return HomeWeekDayDot(
                date: date,
                weekdayLabel: String(BusinessCalendar.weekdayLabel(date).suffix(1)),
                checkedIn: isCheckedIn(status),
                isToday: date == today,
                isFuture: date > today
            )
        }
    }

    public static func weekCheckedInCount(_ dots: [HomeWeekDayDot]) -> Int {
        dots.filter(\.checkedIn).count
    }

    public static func weekEncouragement(checkedInDays: Int) -> String {
        if checkedInDays <= 0 { return "这周从今天开始也很好" }
        return "已经打卡 \(checkedInDays) 天，真棒！"
    }

    public static func isCheckedIn(_ status: String?) -> Bool {
        status == CheckInStatus.completed.rawValue || status == CheckInStatus.explained.rawValue
    }

    public static func showsShareEntry(hasValidRecord: Bool) -> Bool {
        hasValidRecord
    }

    public static func generateTodayCardButtonCount(hasValidRecord: Bool, allCompletePromptVisible: Bool) -> Int {
        var count = showsShareEntry(hasValidRecord: hasValidRecord) ? 1 : 0
        if allCompletePromptVisible && showsBottomGenerateTodayCard {
            count += 1
        }
        return count
    }

    public static func weekColumnSpacing(innerWidth: Double) -> Double {
        if innerWidth < 420 { return 6 }
        if innerWidth < 500 { return 8 }
        return 12
    }

    public static func weekColumnMinWidth(innerWidth: Double) -> Double {
        innerWidth < 420 ? 28 : 32
    }

    public static func weekPersistUsesSideBySide(innerWidth: Double) -> Bool {
        innerWidth >= 400
    }

    public static func showsAllCompletePrompt(planned: Int, completed: Int) -> Bool {
        planned > 0 && completed == planned
    }

    public static func showsIncompleteReasonArea(
        planState: String?,
        plannedCount: Int,
        unfinishedCount: Int
    ) -> Bool {
        guard planState == PlanState.planned.rawValue, plannedCount > 0 else { return false }
        return unfinishedCount > 0
    }
}
