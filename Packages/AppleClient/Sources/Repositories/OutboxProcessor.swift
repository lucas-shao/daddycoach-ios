import Algorithms
import Domain
import Foundation
import Network
import Wire

public actor OutboxProcessor {
    private let store: OutboxStore
    private let client: APIClient
    private let clock: Clock
    private var running = false

    public init(store: OutboxStore, client: APIClient, clock: Clock = SystemClock()) {
        self.store = store
        self.client = client
        self.clock = clock
    }

    public func enqueue(_ item: OutboxItem) throws {
        try store.upsert(record(from: item))
    }

    public func drain() async {
        guard !running else { return }
        running = true
        defer { running = false }
        let now = clock.now()
        let items = ((try? store.loadAll()) ?? []).compactMap(item(from:)).sorted { $0.sequence < $1.sequence }
        for var current in items where OutboxStateMachine.isReadyToSend(current, now: now) {
            current = OutboxStateMachine.reduce(item: current, event: .beginSend, now: now)
            try? store.upsert(record(from: current))
            do {
                let endpoint = Endpoint<JSONValue>(
                    method: current.method,
                    path: current.path,
                    body: current.payloadJSON
                )
                let delivery = try await client.send(endpoint, idempotencyKey: OutboxStateMachine.keyForRetry(current))
                switch delivery {
                case .finished:
                    current = OutboxStateMachine.reduce(item: current, event: .httpSuccess, now: clock.now())
                case .accepted(let ticket):
                    current = OutboxStateMachine.reduce(item: current, event: .accepted(jobId: ticket.jobId), now: clock.now())
                }
            } catch APIError.mathSwitchRequiresConfirm {
                current = OutboxStateMachine.reduce(item: current, event: .conflictOrValidation(code: "STATE_CONFLICT"), now: clock.now())
            } catch {
                current = OutboxStateMachine.reduce(item: current, event: .networkFailure, now: clock.now(), jitter: 0.2)
            }
            try? store.upsert(record(from: current))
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
            lastErrorCode: item.lastErrorCode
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
            lastErrorCode: record.lastErrorCode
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
