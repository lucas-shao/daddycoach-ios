import Domain
import Foundation

public enum OutboxOperationKind: String, Sendable, Hashable, Codable {
    case mediaUpload
    case incompleteVoice
    case activityRecord
    case incompleteReason
    case optionalSwap
    case optionalStart
    case mathSession
    case mathTurn
    case recognition
    case celebrationReceipt
    case dadNoteRead
    case dadNotePlayed
    case other
}

public enum OutboxFailureClass: String, Sendable, Hashable {
    case retryable
    case needsReview
    case mathSwitchConfirm
    case stopNoRetry
    case unauthenticated
    case deviceRevoked
    case mediaGone
    case timeAnomalyConfirm
}

public struct OutboxConflictPresentation: Hashable, Sendable {
    public var title: String
    public var detail: String
    public var code: String

    public init(title: String, detail: String, code: String) {
        self.title = title
        self.detail = detail
        self.code = code
    }
}

public enum OutboxScheduler {
    public static func kind(for path: String) -> OutboxOperationKind {
        if path == "/media/uploads" { return .mediaUpload }
        if path == "/incomplete-reasons/voices" { return .incompleteVoice }
        if path == "/activity-records" { return .activityRecord }
        if path.hasPrefix("/incomplete-reasons") { return .incompleteReason }
        if path.contains("/swap") { return .optionalSwap }
        if path.contains("/start") { return .optionalStart }
        if path == "/math/sessions" { return .mathSession }
        if path.contains("/math/sessions/") && path.hasSuffix("/turns") { return .mathTurn }
        if path.hasPrefix("/recognitions") { return .recognition }
        if path.contains("/celebrations/") { return .celebrationReceipt }
        if path.hasSuffix("/read") { return .dadNoteRead }
        if path.hasSuffix("/played") { return .dadNotePlayed }
        return .other
    }

    public static func classify(status: Int, code: String, requiresConfirm: Bool?) -> OutboxFailureClass {
        if status == 401 { return .unauthenticated }
        if status == 403 && code == "DEVICE_REVOKED" { return .deviceRevoked }
        if status == 403 && (code == "MEDIA_NOT_ACCESSIBLE" || code == "FORBIDDEN") { return .mediaGone }
        if status == 410 { return .mediaGone }
        if status == 409 && code == "STATE_CONFLICT" && requiresConfirm == true { return .mathSwitchConfirm }
        if status == 422 && code == "TIME_ANOMALY_CONFIRM_REQUIRED" { return .timeAnomalyConfirm }
        if status == 409 || status == 422 { return .needsReview }
        if status == 400 { return .stopNoRetry }
        if status == 404 { return .needsReview }
        if status == 413 || status == 415 { return .stopNoRetry }
        if status == 429 || status >= 500 || status == 0 { return .retryable }
        if status == 408 { return .retryable }
        if (400..<500).contains(status) { return .needsReview }
        return .retryable
    }

    public static func presentation(status: Int, code: String) -> OutboxConflictPresentation {
        switch (status, code) {
        case (409, "VERSION_CONFLICT"):
            return OutboxConflictPresentation(title: "内容有更新", detail: "请核对最新进度后再保存", code: code)
        case (409, "IDEMPOTENCY_CONFLICT"):
            return OutboxConflictPresentation(title: "这次提交需要核对", detail: "请先查看是否已经记下", code: code)
        case (409, "STATE_CONFLICT"):
            return OutboxConflictPresentation(title: "当前状态已变化", detail: "请刷新后再试一次", code: code)
        case (409, "SCOPE_CHANGED"):
            return OutboxConflictPresentation(title: "说明范围变了", detail: "有的项目刚刚完成了，请再确认一次", code: code)
        case (409, "DATE_ROLLED_OVER"):
            return OutboxConflictPresentation(title: "已经过了今天", detail: "昨天的说明不能再补交", code: code)
        case (422, "OUTLIER_CONFIRM_REQUIRED"):
            return OutboxConflictPresentation(title: "这个成绩和平时差得比较多", detail: "改一下，或确认就是这个数", code: code)
        case (422, "TIME_ANOMALY_CONFIRM_REQUIRED"):
            return OutboxConflictPresentation(
                title: "这条离线记录的时间看起来不太对",
                detail: "可以保留记录时间，或改用服务器时间后再保存",
                code: code
            )
        case (422, "VALUE_EXCEEDS_HARD_LIMIT"):
            return OutboxConflictPresentation(title: "这个数字太大了", detail: "请改成合理的成绩再记", code: code)
        case (422, "VALIDATION_FAILED"):
            return OutboxConflictPresentation(title: "还有内容需要改一下", detail: "请检查后再提交", code: code)
        case (404, "NOT_FOUND"):
            return OutboxConflictPresentation(title: "这条记录对不上", detail: "请核对项目后再决定是否丢掉", code: code)
        default:
            return OutboxConflictPresentation(title: "需要再核对一次", detail: "请稍后再试或请爸爸帮忙看看", code: code)
        }
    }

    /// 依赖未完成时业务记录不得发送。
    public static func dependenciesSatisfied(_ item: OutboxItem, among items: [OutboxItem]) -> Bool {
        guard let dependsOn = item.dependsOn else { return true }
        guard let parent = items.first(where: { $0.id == dependsOn }) else { return false }
        return parent.state == .acknowledged && (parent.uploadedMediaId?.isEmpty == false || parent.mediaRelativePath == nil)
    }

    public static func mutexKey(for item: OutboxItem) -> String {
        let kind = kind(for: item.path)
        switch kind {
        case .optionalSwap, .optionalStart:
            return "optional-assignment"
        case .incompleteReason, .incompleteVoice:
            return "incomplete-reason"
        case .mathTurn, .mathSession:
            return item.path
        case .activityRecord:
            return "activity-records"
        default:
            return item.path
        }
    }

    public static func isBlockedByMutex(_ item: OutboxItem, inflight: [OutboxItem]) -> Bool {
        let key = mutexKey(for: item)
        return inflight.contains { $0.id != item.id && $0.state == .sending && mutexKey(for: $0) == key }
    }

    /// 二阶段：先挑可发送的媒体上传，再挑依赖已满足的业务写。
    public static func nextSendable(items: [OutboxItem], now: Date) -> OutboxItem? {
        let ordered = items.sorted { lhs, rhs in
            if lhs.sequence != rhs.sequence { return lhs.sequence < rhs.sequence }
            return lhs.originalTime < rhs.originalTime
        }
        let inflight = ordered.filter { $0.state == .sending }
        let ready = ordered.filter { item in
            OutboxStateMachine.isReadyToSend(item, now: now)
                && dependenciesSatisfied(item, among: ordered)
                && !isBlockedByMutex(item, inflight: inflight)
                && OutboxStartupMigration.canSend(item)
        }
        if let media = ready.first(where: {
            let kind = kind(for: $0.path)
            return kind == .mediaUpload || kind == .incompleteVoice
        }) {
            return media
        }
        return ready.first
    }

    public static func bindUploadedMedia(payload: Data?, field: String, mediaId: String) -> Data? {
        guard var object = decodeObject(payload) else {
            return encodeObject([field: mediaId])
        }
        object[field] = mediaId
        return encodeObject(object)
    }

    public static func mediaField(forBusinessPath path: String) -> String? {
        if path.hasPrefix("/incomplete-reasons") && path != "/incomplete-reasons/voices" {
            return "voiceMediaId"
        }
        if path.hasPrefix("/recognitions") { return "mediaId" }
        if path.contains("/english/sessions/") && path.hasSuffix("/attempts") { return "recordingMediaId" }
        return nil
    }

    private static func decodeObject(_ data: Data?) -> [String: Any]? {
        guard let data else { return [:] }
        return (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
    }

    private static func encodeObject(_ object: [String: Any]) -> Data? {
        try? JSONSerialization.data(withJSONObject: object, options: [.sortedKeys])
    }
}

public struct MemoryOutboxStore: OutboxStore, @unchecked Sendable {
    private final class Box: @unchecked Sendable {
        var items: [String: OutboxRecord] = [:]
        let lock = NSLock()
    }

    private let box = Box()

    public init() {}

    public func upsert(_ item: OutboxRecord) throws {
        box.lock.lock()
        defer { box.lock.unlock() }
        box.items[item.id] = item
    }

    public func loadAll() throws -> [OutboxRecord] {
        box.lock.lock()
        defer { box.lock.unlock() }
        return Array(box.items.values)
    }

    public func delete(id: String) throws {
        box.lock.lock()
        defer { box.lock.unlock() }
        box.items.removeValue(forKey: id)
    }

    public func deleteAll() throws {
        box.lock.lock()
        defer { box.lock.unlock() }
        box.items.removeAll()
    }
}

public final class MemoryIncompleteReasonStore: IncompleteReasonStore, @unchecked Sendable {
    private var current: (id: String, version: Int, targetItemIds: [String], status: String)?
    public init() {}
    public func save(id: String, version: Int, targetItemIds: [String], status: String) throws {
        current = (id, version, targetItemIds, status)
    }
    public func loadActive() throws -> (id: String, version: Int, targetItemIds: [String], status: String)? {
        current
    }
    public func clear() throws { current = nil }
}
