import Foundation
import Wire

public enum ActivityTypeErrorPolicy {
    public static let networkUnavailable = "现在连不上，项目还没有改成功，请检查网络后再试"
    public static let unreadableResponse = "项目结果暂时读不出来，请稍后再试"
    public static let genericFailure = "这次没有保存成功，请稍后再试"
    public static let duplicateName = "已经有同名项目了，可以直接用原来的"
    public static let reservedName = "数学和英文有专门的学习流程，不能再用这个名字"
    public static let customLimit = "启用的自定义项目最多 12 个，可以先停用一个再添加"
    public static let unitLocked = "这个项目已经有历史记录，不能改记录方式或单位"
    public static let presetLocked = "这个项目暂时不能删除，请稍后再试"
    public static let versionConflict = "项目刚刚更新过，请刷新后再试"
    public static let futureItemsNeedConfirm = "删除前需要确认移除未来还没完成的安排"
    public static let stateConflict = "这次没有改成功，请检查后再试"
    public static let validationFailed = "项目信息不完整，请检查名称、图标和记录方式"

    public static func userMessage(for error: Error) -> String {
        if PairingErrorPolicy.isTransportFailure(error) {
            return networkUnavailable
        }
        if let apiError = error as? APIError {
            return userMessage(for: apiError)
        }
        return genericFailure
    }

    public static func userMessage(for error: APIError) -> String {
        switch error {
        case .transport:
            return networkUnavailable
        case .decoding:
            return unreadableResponse
        case .unauthenticated, .deviceRevoked:
            return "登录状态失效了，请重新配对后再试"
        case .missingIdempotencyKey:
            return genericFailure
        case .http(let status, let code, let message, _, _):
            return userMessage(status: status, code: code, message: message)
        case .mathSwitchRequiresConfirm, .timeAnomalyConfirmRequired:
            return genericFailure
        }
    }

    public static func userMessage(status: Int, code: String, message: String) -> String {
        let normalized = code.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        switch normalized {
        case "DUPLICATE_NAME", "NAME_TAKEN", "ACTIVITY_TYPE_NAME_TAKEN", "NAME_CONFLICT":
            return chineseMessage(message) ?? duplicateName
        case "RESERVED_NAME", "SUBJECT_NAME_FORBIDDEN":
            return chineseMessage(message) ?? reservedName
        case "CUSTOM_TYPE_LIMIT", "ACTIVITY_TYPE_LIMIT", "LIMIT_EXCEEDED":
            return chineseMessage(message) ?? customLimit
        case "UNIT_LOCKED", "METRIC_LOCKED", "UNIT_CHANGE_FORBIDDEN":
            return chineseMessage(message) ?? unitLocked
        case "PRESET_IMMUTABLE", "PRESET_LOCKED":
            return chineseMessage(message) ?? presetLocked
        case "VERSION_CONFLICT":
            return chineseMessage(message) ?? versionConflict
        case "STATE_CONFLICT":
            if let chinese = chineseMessage(message) { return chinese }
            if message.contains("记录方式") || message.contains("单位") || message.localizedCaseInsensitiveContains("unit") {
                return unitLocked
            }
            return stateConflict
        case "VALIDATION_FAILED", "BAD_REQUEST":
            return chineseMessage(message) ?? validationFailed
        case "RATE_LIMITED":
            return chineseMessage(message) ?? "请求太频繁，请稍等一会儿再试"
        default:
            break
        }
        if status == 409 {
            if let chinese = chineseMessage(message) { return chinese }
            return versionConflict
        }
        if status == 422 {
            return chineseMessage(message) ?? validationFailed
        }
        if status >= 500 {
            return chineseMessage(message) ?? "服务暂时不可用，请稍后再试"
        }
        if (400..<500).contains(status) {
            return chineseMessage(message) ?? genericFailure
        }
        return chineseMessage(message) ?? genericFailure
    }

    public static func isBusinessFailure(_ error: Error) -> Bool {
        if PairingErrorPolicy.isTransportFailure(error) { return false }
        if let apiError = error as? APIError {
            switch apiError {
            case .http, .unauthenticated, .deviceRevoked:
                return true
            default:
                return false
            }
        }
        return false
    }

    static func chineseMessage(_ raw: String?) -> String? {
        PairingErrorPolicy.chineseMessage(raw)
    }
}

public enum ActivityRecordMutationErrorPolicy {
    public static let networkUnavailable = "现在连不上，记录还没有改成功，请检查网络后再试"
    public static let genericFailure = "这次没有改成功，请稍后再试"
    public static let versionConflict = "这条记录刚刚更新过，请刷新后再试"
    public static let notFound = "这条记录已经不在了，列表会重新读取"
    public static let outlierConfirm = "这个成绩和平时差得比较多，确认后再保存"
    public static let hardLimit = "这个成绩超过了可记录的上限，请改一下"

    public static func userMessage(for error: Error) -> String {
        if PairingErrorPolicy.isTransportFailure(error) {
            return networkUnavailable
        }
        guard let apiError = error as? APIError else { return genericFailure }
        switch apiError {
        case .transport:
            return networkUnavailable
        case .decoding:
            return "记录结果暂时读不出来，请稍后再试"
        case .http(let status, let code, let message, _, _):
            let normalized = code.uppercased()
            if normalized == "VERSION_CONFLICT" { return chinese(message) ?? versionConflict }
            if normalized == "NOT_FOUND" || status == 404 { return chinese(message) ?? notFound }
            if normalized == "OUTLIER_CONFIRM_REQUIRED" { return chinese(message) ?? outlierConfirm }
            if normalized == "VALUE_EXCEEDS_HARD_LIMIT" { return chinese(message) ?? hardLimit }
            if status == 409 { return chinese(message) ?? versionConflict }
            if (400..<500).contains(status) { return chinese(message) ?? genericFailure }
            return chinese(message) ?? genericFailure
        default:
            return genericFailure
        }
    }

    public static func outlierToken(from error: Error) -> String? {
        guard case APIError.http(_, let code, _, let payload, _) = error,
              code.uppercased() == "OUTLIER_CONFIRM_REQUIRED"
        else { return nil }
        let token = payload?.confirmToken?.trimmingCharacters(in: .whitespacesAndNewlines)
        return (token?.isEmpty == false) ? token : nil
    }

    private static func chinese(_ raw: String?) -> String? {
        PairingErrorPolicy.chineseMessage(raw)
    }
}
