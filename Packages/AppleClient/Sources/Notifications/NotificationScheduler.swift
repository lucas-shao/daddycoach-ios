import Algorithms
import Domain
import Foundation
import UserNotifications

public protocol NotificationScheduling: AnyObject {
    func requestAuthorization() async -> Bool
    func reschedule(preferences: ReminderPreferences, days: [DayPlanSnapshot], now: Date) async
    func pendingIdentifiers() async -> [String]
}

public final class LocalNotificationScheduler: NSObject, NotificationScheduling, UNUserNotificationCenterDelegate {
    public var onDeepLink: ((DeepLinkIntent) -> Void)?

    public override init() {
        super.init()
        // Package unit tests run inside Xcode's Agents process, not an .app bundle.
        guard Bundle.main.bundleURL.pathExtension == "app" else { return }
        UNUserNotificationCenter.current().delegate = self
    }

    public func requestAuthorization() async -> Bool {
        guard Bundle.main.bundleURL.pathExtension == "app" else { return false }
        return (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
    }

    public func reschedule(preferences: ReminderPreferences, days: [DayPlanSnapshot], now: Date) async {
        guard Bundle.main.bundleURL.pathExtension == "app" else { return }
        let planned = ReminderPlanner.plan(now: now, preferences: preferences, days: days)
        let center = UNUserNotificationCenter.current()
        let pending = await center.pendingNotificationRequests()
        let stale = pending.map(\.identifier).filter { $0.hasPrefix("dc.plan.") }
        center.removePendingNotificationRequests(withIdentifiers: stale)

        for item in planned {
            let content = UNMutableNotificationContent()
            content.title = "DaddyCoach"
            content.body = item.body
            content.sound = .default
            content.categoryIdentifier = ReminderPlanner.category
            content.userInfo = [
                "date": item.date.iso,
                "sequence": item.sequence,
                "intent": item.intent
            ]
            var comps = DateComponents()
            comps.calendar = BusinessCalendar.calendar
            comps.timeZone = BusinessCalendar.timeZone
            comps.year = item.date.year
            comps.month = item.date.month
            comps.day = item.date.day
            comps.hour = item.hour
            comps.minute = item.minute
            let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
            let request = UNNotificationRequest(identifier: item.identifier, content: content, trigger: trigger)
            try? await center.add(request)
        }
    }

    public func pendingIdentifiers() async -> [String] {
        guard Bundle.main.bundleURL.pathExtension == "app" else { return [] }
        return await UNUserNotificationCenter.current().pendingNotificationRequests().map(\.identifier)
    }

    public func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        onDeepLink?(.todayPending)
    }
}
