import Domain
import Foundation
import Wire

/// 冷启动头像、图片缩略、周打卡月份与庆祝图保留的纯策略。
public enum ClientPerformancePolicy {
    public static let dadAvatarMediaIdKey = "dc.family.dadAvatarMediaId"
    public static let lastBusinessDateKey = "dc.family.lastBusinessDate"
    public static let avatarDisplayPoints: Double = 90
    public static let celebrationDisplayPoints: Double = 192

    public static func persistedAvatarMediaId(_ raw: String?) -> String? {
        FamilyAssetPolicy.normalizedId(raw)
    }

    public static func shouldReplaceAvatar(previousMediaId: String?, nextMediaId: String?, hasImage: Bool) -> Bool {
        let previous = persistedAvatarMediaId(previousMediaId)
        let next = persistedAvatarMediaId(nextMediaId)
        if previous != next { return true }
        return next != nil && !hasImage
    }

    public static func thumbnailMaxPixelSize(displayPoints: Double, scale: Double) -> Double {
        max(displayPoints, 1) * max(scale, 1)
    }

    public static func dadImageThumbnailPoints(requestedPoints: Double?) -> Double {
        max(requestedPoints ?? celebrationDisplayPoints, celebrationDisplayPoints)
    }

    /// 本周打卡需要拉取的月份。跨月周会返回两个月，便于并发请求。
    public static func weekCheckInMonths(today: BusinessDate) -> [YearMonth] {
        let start = BusinessCalendar.weekStart(containing: today)
        let end = BusinessCalendar.addingDays(6, to: start)
        var months: [YearMonth] = []
        for date in [start, end, today] {
            let month = YearMonth(year: date.year, month: date.month)
            if !months.contains(month) {
                months.append(month)
            }
        }
        return months
    }

    /// 已有对应缓存图时保留当前庆祝图，避免先清空再闪默认图标。
    public static func shouldKeepCelebrationPhoto(
        currentHasImage: Bool,
        cachedCandidateAvailable: Bool,
        switchingToUncachedDifferentPhoto: Bool
    ) -> Bool {
        if cachedCandidateAvailable { return true }
        if switchingToUncachedDifferentPhoto { return false }
        return currentHasImage
    }

    public static func resolvedBusinessDateISO(
        homeISO: String?,
        bootstrapISO: String?,
        persistedISO: String?,
        localISO: String
    ) -> String {
        homeISO ?? bootstrapISO ?? persistedISO ?? localISO
    }

    /// 目录已在内存中时不必挡住页面去串行拉 `/activity-types`。
    public static func shouldAwaitActivityTypeRefresh(catalogIsEmpty: Bool) -> Bool {
        catalogIsEmpty
    }

    /// `dayDetail.activities` 已带上与 `/activity-records` 对齐的字段时，跳过回填请求。
    public static func dayDetailActivitiesAreEnriched(_ activities: [CheckInActivityDTO]) -> Bool {
        if activities.isEmpty { return true }
        return activities.allSatisfy { activity in
            hasText(activity.source) && activity.businessDate != nil && hasText(activity.metricType)
        }
    }

    public static func shouldBackfillDayActivities(_ activities: [CheckInActivityDTO]) -> Bool {
        !dayDetailActivitiesAreEnriched(activities)
    }

    /// `dayDetail.dadNote == nil` 表示当天没有留言，不再额外请求 `/dad-notes/{date}`。
    public static func shouldFetchDadNoteFallback(dadNote: DadNoteDTO?) -> Bool {
        _ = dadNote
        return false
    }

    /// 区分 `incompleteReasons` 缺省与空数组。无论缺省还是已给出，都不为补原因去打 `/home`。
    public static func shouldFetchHomeForDayDetail(incompleteReasons: [HomeIncompleteReasonDTO]?) -> Bool {
        _ = incompleteReasons
        return false
    }

    public static func incompleteReasonsArePresent(_ incompleteReasons: [HomeIncompleteReasonDTO]?) -> Bool {
        incompleteReasons != nil
    }

    public static func shouldRefreshTodayRecordsForRecordPage(
        isEditing: Bool,
        editingRecordMissingLocally: Bool
    ) -> Bool {
        isEditing && editingRecordMissingLocally
    }

    public static func adjacentBusinessDates(around date: BusinessDate) -> [BusinessDate] {
        [
            BusinessCalendar.addingDays(-1, to: date),
            BusinessCalendar.addingDays(1, to: date)
        ]
    }

    public static func shouldApplyDayDetailResponse(
        requestedDateISO: String,
        selectedDateISO: String,
        generation: Int,
        currentGeneration: Int
    ) -> Bool {
        requestedDateISO == selectedDateISO && generation == currentGeneration
    }

    private static func hasText(_ value: String?) -> Bool {
        guard let value else { return false }
        return !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}
