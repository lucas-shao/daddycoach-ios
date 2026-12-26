import Algorithms
import Domain
import Foundation
import Network
import Wire

public actor OutboxProcessor {
    private let store: OutboxStore
    private let client: APIClient
    private let files: MediaFileStore
    private let clock: Clock
    private var running = false
    public private(set) var lastConflict: OutboxConflictPresentation?
    public var onMathSwitchConfirm: (@Sendable () -> Void)?
    public var onTimeAnomalyConfirm: (@Sendable (APIErrorPayload, String) -> Void)?

    public init(
        store: OutboxStore,
        client: APIClient,
        files: MediaFileStore = MediaFileStore(),
        clock: Clock = SystemClock()
    ) {
        self.store = store
        self.client = client
        self.files = files
        self.clock = clock
    }

    public func enqueue(_ item: OutboxItem) throws {
        try store.upsert(record(from: item))
    }

    public func drain() async {
        guard !running else { return }
        running = true
        defer { running = false }
        var safety = 0
        while safety < 32 {
            safety += 1
            let now = clock.now()
            let items = ((try? store.loadAll()) ?? []).compactMap(item(from:))
            let sendable = FeatureFlags.learningEnabled
                ? items
                : items.filter { !LearningRouteGuard.isLearningRequestPath($0.path) }
            guard var current = OutboxScheduler.nextSendable(items: sendable, now: now) else { break }
            current = OutboxStateMachine.reduce(item: current, event: .beginSend, now: now)
            try? store.upsert(record(from: current))
            do {
                try await send(current, among: items)
            } catch APIError.mathSwitchRequiresConfirm {
                current = OutboxStateMachine.reduce(item: current, event: .conflictOrValidation(code: "STATE_CONFLICT"), now: clock.now())
                lastConflict = OutboxScheduler.presentation(status: 409, code: "STATE_CONFLICT")
                onMathSwitchConfirm?()
                try? store.upsert(record(from: current))
            } catch APIError.timeAnomalyConfirmRequired(let payload, let message, _) {
                current = OutboxStateMachine.reduce(item: current, event: .conflictOrValidation(code: "TIME_ANOMALY_CONFIRM_REQUIRED"), now: clock.now())
                lastConflict = OutboxScheduler.presentation(status: 422, code: "TIME_ANOMALY_CONFIRM_REQUIRED")
                onTimeAnomalyConfirm?(payload, message)
                try? store.upsert(record(from: current))
                break
            } catch APIError.unauthenticated {
                current = OutboxStateMachine.reduce(item: current, event: .authenticationRequired, now: clock.now())
                try? store.upsert(record(from: current))
                break
            } catch APIError.deviceRevoked {
                current = OutboxStateMachine.reduce(item: current, event: .cancel, now: clock.now())
                try? store.upsert(record(from: current))
                break
            } catch APIError.http(let status, let code, _, let payload, _) {
                let classified = OutboxScheduler.classify(status: status, code: code, requiresConfirm: payload?.requiresConfirm)
                switch classified {
                case .retryable:
                    current = OutboxStateMachine.reduce(item: current, event: .retryableHTTP, now: clock.now(), jitter: 0.2)
                case .mathSwitchConfirm:
                    current = OutboxStateMachine.reduce(item: current, event: .conflictOrValidation(code: code), now: clock.now())
                    onMathSwitchConfirm?()
                    lastConflict = OutboxScheduler.presentation(status: status, code: code)
                case .timeAnomalyConfirm:
                    current = OutboxStateMachine.reduce(item: current, event: .conflictOrValidation(code: code), now: clock.now())
                    lastConflict = OutboxScheduler.presentation(status: status, code: code)
                    onTimeAnomalyConfirm?(payload ?? APIErrorPayload(), lastConflict?.detail ?? TimeAnomalyPolicy.defaultMessage)
                case .needsReview, .stopNoRetry, .mediaGone:
                    current = OutboxStateMachine.reduce(item: current, event: .conflictOrValidation(code: code), now: clock.now())
                    lastConflict = OutboxScheduler.presentation(status: status, code: code)
                case .unauthenticated:
                    current = OutboxStateMachine.reduce(item: current, event: .authenticationRequired, now: clock.now())
                case .deviceRevoked:
                    current = OutboxStateMachine.reduce(item: current, event: .conflictOrValidation(code: code), now: clock.now())
                }
                try? store.upsert(record(from: current))
                if classified != .retryable { break }
                if classified == .timeAnomalyConfirm { break }
            } catch {
                current = OutboxStateMachine.reduce(item: current, event: .networkFailure, now: clock.now(), jitter: 0.2)
                try? store.upsert(record(from: current))
                break
            }
        }
    }

    public func loadItems() -> [OutboxItem] {
        ((try? store.loadAll()) ?? []).compactMap(item(from:))
    }

    public func setTimeAnomalyHandler(_ handler: @escaping @Sendable (APIErrorPayload, String) -> Void) {
        onTimeAnomalyConfirm = handler
    }

    public func clearAll() throws {
        try store.deleteAll()
    }

    public func discard(id: String) throws {
        guard var current = loadItems().first(where: { $0.id == id }) else { return }
        current = PendingOutboxPolicy.discard(current)
        try store.upsert(record(from: current))
    }

    public func migrateStuckItems(catalog: [ActivityTypeDTO]) {
        let records = (try? store.loadAll()) ?? []
        let migrated = OutboxStartupMigration.migrate(records: records, catalog: catalog)
        for record in migrated.records {
            try? store.upsert(record)
        }
    }

    private func send(_ current: OutboxItem, among items: [OutboxItem]) async throws {
        var working = current
        let kind = OutboxScheduler.kind(for: working.path)
        if kind == .mediaUpload || kind == .incompleteVoice {
            guard let relative = working.mediaRelativePath else {
                throw APIError.transport("missing media file")
            }
            let data = try files.load(relativePath: relative)
            if kind == .incompleteVoice {
                let endpoint = Endpoints.uploadIncompleteVoice(file: data)
                let delivery = try await client.send(endpoint, idempotencyKey: OutboxStateMachine.keyForRetry(working))
                guard case .finished(let dto) = delivery else { throw APIError.decoding("voice upload") }
                working.uploadedMediaId = dto.mediaId
            } else {
                let purpose = working.lastErrorCode == "INCOMPLETE" ? MediaPurpose.incompleteReasonVoice.rawValue : MediaPurpose.recognitionCrop.rawValue
                let mime = relative.hasSuffix(".m4a") ? "audio/mp4" : "image/jpeg"
                let endpoint = Endpoints.uploadMedia(purpose: purpose == MediaPurpose.incompleteReasonVoice.rawValue ? purpose : MediaPurpose.recognitionCrop.rawValue, file: data, filename: relative, mimeType: mime)
                let delivery = try await client.send(endpoint, idempotencyKey: OutboxStateMachine.keyForRetry(working))
                guard case .finished(let dto) = delivery else { throw APIError.decoding("media upload") }
                working.uploadedMediaId = dto.mediaId
            }
            working = OutboxStateMachine.reduce(item: working, event: .httpSuccess, now: clock.now())
            try store.upsert(record(from: working))
            try bindDependents(of: working)
            return
        }

        if let parentId = working.dependsOn,
           let parent = items.first(where: { $0.id == parentId }),
           let mediaId = parent.uploadedMediaId,
           let field = OutboxScheduler.mediaField(forBusinessPath: working.path) {
            working.payloadJSON = OutboxScheduler.bindUploadedMedia(payload: working.payloadJSON, field: field, mediaId: mediaId)
        }

        let endpoint = Endpoint<JSONValue>(
            method: working.method,
            path: working.path,
            body: working.payloadJSON
        )
        let delivery = try await client.send(endpoint, idempotencyKey: OutboxStateMachine.keyForRetry(working))
        switch delivery {
        case .finished:
            working = OutboxStateMachine.reduce(item: working, event: .httpSuccess, now: clock.now())
        case .accepted(let ticket):
            working = OutboxStateMachine.reduce(item: working, event: .accepted(jobId: ticket.jobId), now: clock.now())
        }
        try store.upsert(record(from: working))
    }

    private func bindDependents(of upload: OutboxItem) throws {
        guard let mediaId = upload.uploadedMediaId else { return }
        let all = try store.loadAll()
        for record in all where record.dependsOn == upload.id {
            var next = record
            if let field = OutboxScheduler.mediaField(forBusinessPath: record.path) {
                next.payloadJSON = OutboxScheduler.bindUploadedMedia(payload: record.payloadJSON, field: field, mediaId: mediaId)
            }
            try store.upsert(next)
        }
    }

    private func record(from item: OutboxItem) -> OutboxRecord {
        OutboxRecord(
            id: item.id,
            generation: item.generation,
            sequence: item.sequence,
            method: item.method,
            path: item.path,
            payloadJSON: item.payloadJSON,
            mediaRelativePath: item.mediaRelativePath,
            idempotencyKey: item.idempotencyKey,
            dependsOn: item.dependsOn,
            originalTime: item.originalTime,
            attemptCount: item.attemptCount,
            nextRetryAt: item.nextRetryAt,
            state: item.state.rawValue,
            jobId: item.jobId,
            lastErrorCode: item.lastErrorCode,
            uploadedMediaId: item.uploadedMediaId
        )
    }

    private func item(from record: OutboxRecord) -> OutboxItem? {
        guard let state = OutboxState(rawValue: record.state) else { return nil }
        return OutboxItem(
            id: record.id,
            generation: record.generation,
            sequence: record.sequence,
            method: record.method,
            path: record.path,
            payloadJSON: record.payloadJSON,
            mediaRelativePath: record.mediaRelativePath,
            idempotencyKey: record.idempotencyKey,
            dependsOn: record.dependsOn,
            originalTime: record.originalTime,
            attemptCount: record.attemptCount,
            nextRetryAt: record.nextRetryAt,
            state: state,
            jobId: record.jobId,
            lastErrorCode: record.lastErrorCode,
            uploadedMediaId: record.uploadedMediaId
        )
    }
}

public final class NetworkRecoveryMonitor: @unchecked Sendable {
    private let monitor = NWPathMonitor()
    private let queue = DispatchQueue(label: "dc.network.monitor")
    public var onAvailable: (() -> Void)?

    public init() {}

    public func start() {
        monitor.pathUpdateHandler = { [weak self] path in
            if path.status == .satisfied {
                self?.onAvailable?()
            }
        }
        monitor.start(queue: queue)
    }

    public func stop() {
        monitor.cancel()
    }
}
