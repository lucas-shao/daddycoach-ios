import Foundation

/// 记录成功后的出栈守卫，以及周计划保存后的停留约束。
public enum RecordNavigationPolicy {
    public static let weeklyPlanSavedToast = "周计划已保存"
    public static let weeklyPlanSavedToastNanoseconds: UInt64 = 2_000_000_000

    public struct Origin: Equatable, Sendable {
        public var path: [AppRoute]
        public var navigationId: String

        public init(path: [AppRoute], navigationId: String) {
            self.path = path
            self.navigationId = navigationId
        }
    }

    public static func isRecordRoute(_ route: AppRoute?) -> Bool {
        guard let route else { return false }
        if case .recordActivity = route { return true }
        if case .recordActivityEdit = route { return true }
        return false
    }

    /// 仅当发起记录的同一页仍在栈顶、且导航实例未重建时才允许出栈。
    public static func shouldPopAfterRecord(
        currentPath: [AppRoute],
        currentNavigationId: String,
        origin: Origin
    ) -> Bool {
        guard currentNavigationId == origin.navigationId else { return false }
        guard currentPath == origin.path else { return false }
        return isRecordRoute(currentPath.last)
    }

    public static func pathAfterSuccessfulSave(currentPath: [AppRoute]) -> [AppRoute] {
        currentPath
    }

    public static func weekSelectionAfterSave(showingNextWeek: Bool) -> Bool {
        showingNextWeek
    }

    public static func selectedDayAfterSave(selectedDayISO: String?) -> String? {
        selectedDayISO
    }
}
