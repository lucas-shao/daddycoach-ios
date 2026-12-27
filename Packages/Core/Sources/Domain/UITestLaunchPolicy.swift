import Foundation

public enum UITestLaunchPolicy {
    public static let environmentKey = "DADDYCOACH_UI_TEST"
    public static let weeklyPlanSave = "weekly-plan-save"
    public static let weeklyPlanSaveFailure = "weekly-plan-save-failure"
    public static let delayedRecordPop = "delayed-record-pop"
    public static let settingsMute = "settings-mute"
    public static let homeV6 = "home-v6"
    public static let homeEdit = "home-edit"
    public static let homeReason = "home-reason"
    public static let homeReasonSubmit = "home-reason-submit"
    public static let growthV1 = "growth-v1"
    public static let homeLatestNote = "home-latest-note"
    public static let homeNoLatestNote = "home-no-latest-note"
    public static let growthVoiceOnlyNote = "growth-voice-only-note"
    public static let homeComplete = "home-complete"
    public static let activityManage = "activity-manage"
    public static let activityManageConflict = "activity-manage-conflict"
    public static let customActivityPicker = "custom-activity-picker"
    public static let pianoSoftDeleted = "piano-soft-deleted"
    public static let homeDailyPoemLong = "home-daily-poem-long"
    public static let recordSubmitFastFeedback = "record-submit-fast-feedback"

    public static func scenario(environment: [String: String] = ProcessInfo.processInfo.environment) -> String? {
        let raw = environment[environmentKey]?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return raw.isEmpty ? nil : raw
    }

    public static func isEnabled(environment: [String: String] = ProcessInfo.processInfo.environment) -> Bool {
        scenario(environment: environment) != nil
    }
}
