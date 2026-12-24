import Domain
import Foundation
import SwiftData

@Model
public final class HomeSnapshotRecord {
    @Attribute(.unique) public var businessDate: String
    public var payload: Data
    public var updatedAt: Date

    public init(businessDate: String, payload: Data, updatedAt: Date = Date()) {
        self.businessDate = businessDate
        self.payload = payload
        self.updatedAt = updatedAt
    }
}

@Model
public final class OutboxItemRecord {
    @Attribute(.unique) public var id: String
    public var generation: Int
    public var sequence: Int
    public var method: String
    public var path: String
    public var payloadJSON: Data?
    public var mediaRelativePath: String?
    public var idempotencyKey: String
    public var dependsOn: String?
    public var originalTime: Date
    public var attemptCount: Int
    public var nextRetryAt: Date?
    public var state: String
    public var jobId: String?
    public var lastErrorCode: String?
    public var uploadedMediaId: String?

    public init(from record: OutboxRecord) {
        self.id = record.id
        self.generation = record.generation
        self.sequence = record.sequence
        self.method = record.method
        self.path = record.path
        self.payloadJSON = record.payloadJSON
        self.mediaRelativePath = record.mediaRelativePath
        self.idempotencyKey = record.idempotencyKey
        self.dependsOn = record.dependsOn
        self.originalTime = record.originalTime
        self.attemptCount = record.attemptCount
        self.nextRetryAt = record.nextRetryAt
        self.state = record.state
        self.jobId = record.jobId
        self.lastErrorCode = record.lastErrorCode
        self.uploadedMediaId = record.uploadedMediaId
    }

    public func asRecord() -> OutboxRecord {
        OutboxRecord(
            id: id,
            generation: generation,
            sequence: sequence,
            method: method,
            path: path,
            payloadJSON: payloadJSON,
            mediaRelativePath: mediaRelativePath,
            idempotencyKey: idempotencyKey,
            dependsOn: dependsOn,
            originalTime: originalTime,
            attemptCount: attemptCount,
            nextRetryAt: nextRetryAt,
            state: state,
            jobId: jobId,
            lastErrorCode: lastErrorCode,
            uploadedMediaId: uploadedMediaId
        )
    }
}

@Model
public final class JobLinkRecord {
    @Attribute(.unique) public var jobId: String
    public var outboxId: String
    public var createdAt: Date

    public init(jobId: String, outboxId: String, createdAt: Date = Date()) {
        self.jobId = jobId
        self.outboxId = outboxId
        self.createdAt = createdAt
    }
}

@Model
public final class MediaRefRecord {
    @Attribute(.unique) public var mediaId: String
    public var relativePath: String
    public var purpose: String
    public var expiresAt: Date?

    public init(mediaId: String, relativePath: String, purpose: String, expiresAt: Date?) {
        self.mediaId = mediaId
        self.relativePath = relativePath
        self.purpose = purpose
        self.expiresAt = expiresAt
    }
}

@Model
public final class IncompleteReasonSnapshotRecord {
    @Attribute(.unique) public var reasonId: String
    public var version: Int
    public var status: String
    public var targetItemIdsJSON: Data
    public var updatedAt: Date

    public init(reasonId: String, version: Int, status: String, targetItemIdsJSON: Data, updatedAt: Date = Date()) {
        self.reasonId = reasonId
        self.version = version
        self.status = status
        self.targetItemIdsJSON = targetItemIdsJSON
        self.updatedAt = updatedAt
    }
}

@Model
public final class CelebrationReceiptRecord {
    @Attribute(.unique) public var eventId: String
    public var presented: Bool
    public var played: Bool
    public var skipped: Bool

    public init(eventId: String, presented: Bool, played: Bool, skipped: Bool) {
        self.eventId = eventId
        self.presented = presented
        self.played = played
        self.skipped = skipped
    }
}

public enum PersistenceSchema {
    public static var models: [any PersistentModel.Type] {
        [
            HomeSnapshotRecord.self,
            OutboxItemRecord.self,
            JobLinkRecord.self,
            MediaRefRecord.self,
            IncompleteReasonSnapshotRecord.self,
            CelebrationReceiptRecord.self
        ]
    }

    public static func makeContainer(inMemory: Bool = false) throws -> ModelContainer {
        let schema = Schema(models)
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: inMemory)
        return try ModelContainer(for: schema, configurations: [config])
    }
}
