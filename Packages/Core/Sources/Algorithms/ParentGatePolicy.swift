import Foundation

public enum SensitiveSettingsSection: String, Sendable, Hashable {
    case family
    case pairing
    case privacy
}

public enum ParentGatePolicy {
    public static let tokenTTL: TimeInterval = 10 * 60

    public static func requiresParentVerification(_ section: SensitiveSettingsSection) -> Bool {
        switch section {
        case .family, .pairing, .privacy:
            return true
        }
    }

    public static func isTokenValid(token: String?, expiresAt: Date?, now: Date) -> Bool {
        guard let token, !token.isEmpty, let expiresAt else { return false }
        return now < expiresAt
    }

    public static func nicknameAllowed(_ raw: String) -> Bool {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return (1...12).contains(trimmed.count)
    }
}

public struct LocalStorageOverview: Sendable, Hashable {
    public var mediaBytes: Int
    public var audioFileCount: Int
    public var imageFileCount: Int
    public var pendingOutboxCount: Int
    public var snapshotCount: Int

    public init(mediaBytes: Int, audioFileCount: Int, imageFileCount: Int, pendingOutboxCount: Int, snapshotCount: Int) {
        self.mediaBytes = mediaBytes
        self.audioFileCount = audioFileCount
        self.imageFileCount = imageFileCount
        self.pendingOutboxCount = pendingOutboxCount
        self.snapshotCount = snapshotCount
    }

    public var mediaLabel: String {
        if mediaBytes < 1024 { return "\(mediaBytes) B" }
        if mediaBytes < 1024 * 1024 { return String(format: "%.1f KB", Double(mediaBytes) / 1024) }
        return String(format: "%.1f MB", Double(mediaBytes) / 1024 / 1024)
    }
}

public enum PrivacyCleanupPolicy {
    public static let mediaConfirm = "清理本地音频和图片缓存后，需要时会重新下载。云端已同步的记录还在。"
    public static let outboxConfirm = "清理待同步队列会丢掉尚未上传的本地草稿，已经同步到云端的记录不受影响。"
    public static let unbindConfirm = "解绑会清除本机设备凭证，并停止待同步队列。云端记录仍由爸爸在手机上管理。"
}
