import Domain
import Foundation

public struct ReminderPreferences: Sendable, Hashable {
    public var enabled: Bool
    public var firstHour: Int
    public var firstMinute: Int
    public var secondEnabled: Bool
    public var secondHour: Int
    public var secondMinute: Int

    public init(
        enabled: Bool = true,
        firstHour: Int = 18,
        firstMinute: Int = 30,
        secondEnabled: Bool = false,
        secondHour: Int = 20,
        secondMinute: Int = 0
    ) {
        self.enabled = enabled
        self.firstHour = firstHour
        self.firstMinute = firstMinute
        self.secondEnabled = secondEnabled
        self.secondHour = secondHour
        self.secondMinute = secondMinute
    }
}

public struct DayPlanSnapshot: Sendable, Hashable {
    public var date: BusinessDate
    public var hasFormalPlan: Bool
    public var isRestDay: Bool
    public var unfinishedUnexplainedCount: Int
    public var mandatoryCount: Int
    public var expectedDrawCount: Int

    public init(
        date: BusinessDate,
        hasFormalPlan: Bool,
        isRestDay: Bool,
        unfinishedUnexplainedCount: Int,
        mandatoryCount: Int,
        expectedDrawCount: Int
    ) {
        self.date = date
        self.hasFormalPlan = hasFormalPlan
        self.isRestDay = isRestDay
        self.unfinishedUnexplainedCount = unfinishedUnexplainedCount
        self.mandatoryCount = mandatoryCount
        self.expectedDrawCount = expectedDrawCount
    }
}

public struct PlannedReminder: Sendable, Hashable {
    public var identifier: String
    public var date: BusinessDate
    public var sequence: Int
    public var hour: Int
    public var minute: Int
    public var body: String
    public var intent: String
}

public enum ReminderPlanner {
    public static let horizonDays = 14
    public static let category = "DC_PLAN"
    public static let intentTodayPending = "todayPending"

    public static func identifier(date: BusinessDate, sequence: Int) -> String {
        "dc.plan.\(date.iso).\(sequence)"
    }

    public static func plan(
        now: Date,
        preferences: ReminderPreferences,
        days: [DayPlanSnapshot],
        usedSlots: Set<String> = []
    ) -> [PlannedReminder] {
        guard preferences.enabled else { return [] }
        let today = BusinessCalendar.businessDate(from: now)
        var result: [PlannedReminder] = []
        let calendar = BusinessCalendar.calendar

        for offset in 0..<horizonDays {
            let date = BusinessCalendar.addingDays(offset, to: today)
            guard let snapshot = days.first(where: { $0.date == date }) else { continue }
            if !snapshot.hasFormalPlan || snapshot.isRestDay { continue }

            let pending: Int
            if date == today {
                pending = snapshot.unfinishedUnexplainedCount
            } else {
                pending = snapshot.mandatoryCount + snapshot.expectedDrawCount
            }
            if pending <= 0 { continue }

            let slots: [(Int, Int, Int)] = {
                var values = [(1, preferences.firstHour, preferences.firstMinute)]
                if preferences.secondEnabled {
                    values.append((2, preferences.secondHour, preferences.secondMinute))
                }
                return values
            }()

            for (sequence, hour, minute) in slots {
                let id = identifier(date: date, sequence: sequence)
                if usedSlots.contains(id) { continue }
                var comps = DateComponents()
                comps.year = date.year
                comps.month = date.month
                comps.day = date.day
                comps.hour = hour
                comps.minute = minute
                comps.timeZone = BusinessCalendar.timeZone
                guard let fire = calendar.date(from: comps), fire > now else { continue }
                result.append(
                    PlannedReminder(
                        identifier: id,
                        date: date,
                        sequence: sequence,
                        hour: hour,
                        minute: minute,
                        body: ProductCopy.reminderLockScreen,
                        intent: intentTodayPending
                    )
                )
            }
        }
        return result
    }
}

public enum MathSwitchPolicy {
    /// 第 2 步起且 IN_PROGRESS 需要确认；第 1 步未作答可直接换。
    public static func requiresConfirm(status: String, stage: String, hasAnswered: Bool) -> Bool {
        guard status == "IN_PROGRESS" else { return false }
        if stage == "think" && !hasAnswered { return false }
        return stage == "try" || stage == "explain" || stage == "variants" || hasAnswered
    }
}
