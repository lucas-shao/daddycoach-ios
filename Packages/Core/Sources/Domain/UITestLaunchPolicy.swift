import Foundation

public enum UITestLaunchPolicy {
    public static let environmentKey = "DADDYCOACH_UI_TEST"
    public static let weeklyPlanSave = "weekly-plan-save"
    public static let weeklyPlanSaveFailure = "weekly-plan-save-failure"
    public static let delayedRecordPop = "delayed-record-pop"

    public static func scenario(environment: [String: String] = ProcessInfo.processInfo.environment) -> String? {
        let raw = environment[environmentKey]?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return raw.isEmpty ? nil : raw
    }

    public static func isEnabled(environment: [String: String] = ProcessInfo.processInfo.environment) -> Bool {
        scenario(environment: environment) != nil
    }
}
