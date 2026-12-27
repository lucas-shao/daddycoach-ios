import Domain
import Foundation
import Wire

/// 按业务日缓存已同步的 activity_record，并与待同步 outbox 合并。不写业务库、不改 outbox。
public enum ActivityRecordCachePolicy {
    public static func storageKey(businessDate: BusinessDate) -> String {
        "dc.activityRecords.\(businessDate.iso)"
    }

    public static func recordsForDay(_ records: [ActivityRecordDTO], businessDate: BusinessDate) -> [ActivityRecordDTO] {
        records.filter { $0.businessDate == businessDate }
    }

    public static func mergedDailyRecords(
        cached: [ActivityRecordDTO],
        fetched: [ActivityRecordDTO]?,
        pending: [ActivityRecordDTO],
        businessDate: BusinessDate
    ) -> [ActivityRecordDTO] {
        let base = recordsForDay(fetched ?? cached, businessDate: businessDate)
        let extras = pendingRecordsNotCovered(pending, existing: base, businessDate: businessDate)
        return ActivityHistoryPolicy.sorted(RecordPresentationPolicy.deduplicated(base + extras))
    }

    public static func replacingDay(
        cache: [String: [ActivityRecordDTO]],
        businessDate: BusinessDate,
        records: [ActivityRecordDTO]
    ) -> [String: [ActivityRecordDTO]] {
        var next = cache
        next[businessDate.iso] = RecordPresentationPolicy.deduplicated(recordsForDay(records, businessDate: businessDate))
        return next
    }

    public static func upserting(
        cache: [String: [ActivityRecordDTO]],
        record: ActivityRecordDTO
    ) -> [String: [ActivityRecordDTO]] {
        var next = cache
        let day = record.businessDate.iso
        next[day] = RecordPresentationPolicy.upserting(next[day] ?? [], record: record)
        return next
    }

    public static func removing(
        cache: [String: [ActivityRecordDTO]],
        recordId: String,
        businessDate: BusinessDate? = nil
    ) -> [String: [ActivityRecordDTO]] {
        var next = cache
        if let businessDate {
            next[businessDate.iso] = (next[businessDate.iso] ?? []).filter { $0.id != recordId }
            return next
        }
        for key in next.keys {
            next[key] = (next[key] ?? []).filter { $0.id != recordId }
        }
        return next
    }

    public static func pendingRecords(
        from outbox: [OutboxRecord],
        catalog: [ActivityTypeDTO],
        businessDate: BusinessDate
    ) -> [ActivityRecordDTO] {
        outbox.compactMap { item in
            pendingRecord(from: item, catalog: catalog, businessDate: businessDate)
        }
    }

    public static func pendingRecord(
        from item: OutboxRecord,
        catalog: [ActivityTypeDTO],
        businessDate: BusinessDate
    ) -> ActivityRecordDTO? {
        guard item.path == "/activity-records", item.method.uppercased() == "POST" else { return nil }
        guard PendingOutboxPolicy.isPending(state: item.state) else { return nil }
        guard let payload = item.payloadJSON,
              let request = try? JSONDecoder().decode(CreateActivityRecordRequest.self, from: payload)
        else { return nil }
        let type = ActivityTypeIdentity.catalogEntry(matching: request.activityTypeId, in: catalog)
        return ActivityRecordDTO(
            id: "local-\(item.idempotencyKey)",
            activityTypeId: request.activityTypeId,
            name: type?.name,
            value: request.value,
            unit: type?.unit,
            completedAt: request.completedAt,
            businessDate: businessDate,
            source: request.planItemId == nil ? "extra" : "plan",
            isBreakthrough: false,
            version: 1,
            metricType: type?.metricType
        )
    }

    public static func pendingRecordsNotCovered(
        _ pending: [ActivityRecordDTO],
        existing: [ActivityRecordDTO],
        businessDate: BusinessDate
    ) -> [ActivityRecordDTO] {
        recordsForDay(pending, businessDate: businessDate).filter { pendingRecord in
            !existing.contains(where: { covers($0, pending: pendingRecord) })
        }
    }

    public static func covers(_ existing: ActivityRecordDTO, pending: ActivityRecordDTO) -> Bool {
        if existing.id == pending.id { return true }
        return existing.activityTypeId == pending.activityTypeId
            && existing.value == pending.value
            && existing.completedAt == pending.completedAt
    }
}
