import Foundation

public enum ProductCopy {
    /// B4 统一安抚文案。服务端 successMessage 缺失或为空时使用。
    public static let incompleteReasonSuccess = "谢谢你告诉爸爸，今天辛苦啦，先休息一下吧"

    /// B3 换题确认。
    public static let mathSwitchConfirm = "要换一道新题吗？刚才这道题会自动帮你保存"

    public static let restDay = "今天休息"
    public static let unplanned = "还没有安排"
    public static let waitingSync = "等待同步"
    public static let offlinePB = "已记下，联网后确认最佳成绩"
    public static let offlineOptional = "联网后查看今日选择"
    public static let aiBusy = "爸爸教练暂时忙，稍后再试吧。"
    public static let waitABit = "还要再等一会儿，你可以先做别的。"
    public static let waitTooLong = "这次等得有点久，再试一次吧。"
    public static let reminderLockScreen = "今天的小目标准备好啦，来看看吧！"
    public static let firstPBEmpty = "等你来记录第一次"
    public static let swapUsed = "今天的换一换已经用过啦"
    public static let challengeSkip = "先不做了"
    public static let challengeLater = "今天先到这里"
    public static let englishUntrusted = "这次先听回放，再慢慢跟读一遍就好。"
    public static let timeAnomalyKeep = "保留记录时间"
    public static let timeAnomalyServer = "改用服务器时间"

    public static func resolvedSuccessMessage(_ server: String?) -> String {
        let trimmed = server?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? incompleteReasonSuccess : trimmed
    }
}

public enum TranscriptPolicy {
    /// B1：仅 transcriptAvailable 为 true 且 transcript 去空白换行后非空才渲染转写区。
    public static func shouldRenderTranscript(transcriptAvailable: Bool?, transcript: String?) -> Bool {
        guard transcriptAvailable == true else { return false }
        return normalizedTranscript(transcript) != nil
    }

    public static func normalizedTranscript(_ transcript: String?) -> String? {
        guard let transcript else { return nil }
        let collapsed = transcript
            .replacingOccurrences(of: "\r\n", with: "\n")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return collapsed.isEmpty ? nil : collapsed
    }
}

public enum AIDegradation {
    /// B6：同步 200 只看 ai.status == "degraded"。
    public static func isDegraded(status: String?) -> Bool {
        status == "degraded"
    }
}
