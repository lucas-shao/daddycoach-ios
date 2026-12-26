import Foundation

/// MVP 默认关闭学科能力。底层页面与接口代码保留，关闭态不展示、不请求。
public enum FeatureFlags {
    public static var learningEnabled = false
}

public enum LearningRouteGuard {
    public static func isLearningRoute(_ route: AppRoute) -> Bool {
        switch route {
        case .wrongBook, .wrongBookDetail, .mathEntry, .mathTutor, .mathPractice,
             .englishEntry, .englishPractice, .capture, .dailyChallenge, .dailyChallengeItem:
            return true
        default:
            return false
        }
    }

    public static func isLearningOverlay(_ overlay: OverlayRoute) -> Bool {
        if case .mathSwitchConfirm = overlay { return true }
        return false
    }

    /// 关闭态把学科路由收回首页；开启态原样放行。
    public static func resolved(_ route: AppRoute, learningEnabled: Bool = FeatureFlags.learningEnabled) -> AppRoute {
        if !learningEnabled && isLearningRoute(route) {
            return .home
        }
        return route
    }

    public static func sanitizedPath(
        _ path: [AppRoute],
        learningEnabled: Bool = FeatureFlags.learningEnabled
    ) -> [AppRoute] {
        guard !learningEnabled else { return path }
        return path.filter { !isLearningRoute($0) }
    }

    public static func resolvedHomeEntry(
        _ entry: HomeEntry,
        learningEnabled: Bool = FeatureFlags.learningEnabled
    ) -> AppRoute {
        resolved(entry.destination, learningEnabled: learningEnabled)
    }

    public static func shouldSkipLearningRequests(learningEnabled: Bool = FeatureFlags.learningEnabled) -> Bool {
        !learningEnabled
    }

    public static func isLearningRequestPath(_ path: String) -> Bool {
        let trimmed = path.hasPrefix("/") ? path : "/\(path)"
        let prefixes = [
            "/math",
            "/english",
            "/recognitions",
            "/daily-challenges",
            "/mistakes"
        ]
        return prefixes.contains { trimmed == $0 || trimmed.hasPrefix($0 + "/") }
    }
}

public enum SpeechProbePolicy {
    /// 冷启动与诊断只探测未完成说明所需的中文端侧识别。学科开启时才探测额外 locale。
    public static func localesToProbe(learningEnabled: Bool = FeatureFlags.learningEnabled) -> [String] {
        learningEnabled ? ["zh-CN", "en-US"] : ["zh-CN"]
    }

    public static func shouldProbeEnglish(learningEnabled: Bool = FeatureFlags.learningEnabled) -> Bool {
        learningEnabled
    }
}

public enum CameraPermissionPolicy {
    /// MVP 无拍照用途时隐藏说明，也不主动申请。
    public static func showsCameraPermissionUI(learningEnabled: Bool = FeatureFlags.learningEnabled) -> Bool {
        learningEnabled
    }

    public static func shouldRequestCameraOnLaunch(learningEnabled: Bool = FeatureFlags.learningEnabled) -> Bool {
        false && learningEnabled
    }
}
