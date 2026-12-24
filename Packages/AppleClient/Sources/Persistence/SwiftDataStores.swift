import Domain
import Foundation
import SwiftData

@ModelActor
public actor SwiftDataOutboxStore {
    public func upsert(_ item: OutboxRecord) throws {
        let id = item.id
        let descriptor = FetchDescriptor<OutboxItemRecord>(predicate: #Predicate { $0.id == id })
        if let existing = try modelContext.fetch(descriptor).first {
            existing.generation = item.generation
            existing.sequence = item.sequence
            existing.method = item.method
            existing.path = item.path
            existing.payloadJSON = item.payloadJSON
            existing.mediaRelativePath = item.mediaRelativePath
            existing.idempotencyKey = item.idempotencyKey
            existing.dependsOn = item.dependsOn
            existing.originalTime = item.originalTime
            existing.attemptCount = item.attemptCount
            existing.nextRetryAt = item.nextRetryAt
            existing.state = item.state
            existing.jobId = item.jobId
            existing.lastErrorCode = item.lastErrorCode
            existing.uploadedMediaId = item.uploadedMediaId
        } else {
            modelContext.insert(OutboxItemRecord(from: item))
        }
        try modelContext.save()
    }

    public func loadAll() throws -> [OutboxRecord] {
        try modelContext.fetch(FetchDescriptor<OutboxItemRecord>()).map { $0.asRecord() }
    }

    public func delete(id: String) throws {
        let descriptor = FetchDescriptor<OutboxItemRecord>(predicate: #Predicate { $0.id == id })
        for item in try modelContext.fetch(descriptor) {
            modelContext.delete(item)
        }
        try modelContext.save()
    }

    public func deleteAll() throws {
        for item in try modelContext.fetch(FetchDescriptor<OutboxItemRecord>()) {
            modelContext.delete(item)
        }
        try modelContext.save()
    }
}

public final class SwiftDataSnapshotStore: SnapshotStore, @unchecked Sendable {
    private let container: ModelContainer

    public init(container: ModelContainer) {
        self.container = container
    }

    public func saveHomeJSON(_ data: Data, date: BusinessDate) throws {
        let context = ModelContext(container)
        let key = date.iso
        let descriptor = FetchDescriptor<HomeSnapshotRecord>(predicate: #Predicate { $0.businessDate == key })
        if let existing = try context.fetch(descriptor).first {
            existing.payload = data
            existing.updatedAt = Date()
        } else {
            context.insert(HomeSnapshotRecord(businessDate: key, payload: data))
        }
        try context.save()
    }

    public func loadHomeJSON(date: BusinessDate) throws -> Data? {
        let context = ModelContext(container)
        let key = date.iso
        let descriptor = FetchDescriptor<HomeSnapshotRecord>(predicate: #Predicate { $0.businessDate == key })
        return try context.fetch(descriptor).first?.payload
    }
}

public final class SwiftDataIncompleteReasonStore: IncompleteReasonStore, @unchecked Sendable {
    private let container: ModelContainer

    public init(container: ModelContainer) {
        self.container = container
    }

    public func save(id: String, version: Int, targetItemIds: [String], status: String) throws {
        let context = ModelContext(container)
        let data = try JSONEncoder().encode(targetItemIds)
        let descriptor = FetchDescriptor<IncompleteReasonSnapshotRecord>(predicate: #Predicate { $0.reasonId == id })
        if let existing = try context.fetch(descriptor).first {
            existing.version = version
            existing.status = status
            existing.targetItemIdsJSON = data
            existing.updatedAt = Date()
        } else {
            context.insert(
                IncompleteReasonSnapshotRecord(
                    reasonId: id,
                    version: version,
                    status: status,
                    targetItemIdsJSON: data
                )
            )
        }
        try context.save()
    }

    public func loadActive() throws -> (id: String, version: Int, targetItemIds: [String], status: String)? {
        let context = ModelContext(container)
        let records = try context.fetch(FetchDescriptor<IncompleteReasonSnapshotRecord>())
        guard let active = records.first(where: { $0.status == "active" }) ?? records.first else { return nil }
        let ids = (try? JSONDecoder().decode([String].self, from: active.targetItemIdsJSON)) ?? []
        return (active.reasonId, active.version, ids, active.status)
    }

    public func clear() throws {
        let context = ModelContext(container)
        for item in try context.fetch(FetchDescriptor<IncompleteReasonSnapshotRecord>()) {
            context.delete(item)
        }
        try context.save()
    }
}

public final class BridgedOutboxStore: OutboxStore, @unchecked Sendable {
    private let actorStore: SwiftDataOutboxStore

    public init(container: ModelContainer) {
        self.actorStore = SwiftDataOutboxStore(modelContainer: container)
    }

    public func upsert(_ item: OutboxRecord) throws {
        let semaphore = DispatchSemaphore(value: 0)
        var captured: Error?
        Task {
            do { try await actorStore.upsert(item) } catch { captured = error }
            semaphore.signal()
        }
        semaphore.wait()
        if let captured { throw captured }
    }

    public func loadAll() throws -> [OutboxRecord] {
        let semaphore = DispatchSemaphore(value: 0)
        var result: [OutboxRecord] = []
        var captured: Error?
        Task {
            do { result = try await actorStore.loadAll() } catch { captured = error }
            semaphore.signal()
        }
        semaphore.wait()
        if let captured { throw captured }
        return result
    }

    public func delete(id: String) throws {
        let semaphore = DispatchSemaphore(value: 0)
        var captured: Error?
        Task {
            do { try await actorStore.delete(id: id) } catch { captured = error }
            semaphore.signal()
        }
        semaphore.wait()
        if let captured { throw captured }
    }

    public func deleteAll() throws {
        let semaphore = DispatchSemaphore(value: 0)
        var captured: Error?
        Task {
            do { try await actorStore.deleteAll() } catch { captured = error }
            semaphore.signal()
        }
        semaphore.wait()
        if let captured { throw captured }
    }
}
