import Algorithms
import Domain
import Foundation
import Wire
import XCTest

final class R5ShareCardFixTests: XCTestCase {
    private let today = BusinessDate(iso: "2026-12-26")!

    func testPBDeltaResolvesFromCelebrationHistoryAndHomeEntryEvents() {
        let record = englishRecord(value: 35, breakthrough: true)
        let catalog = englishCatalog()
        let celebration = BreakthroughEventDTO(
            activityTypeId: "english_daily",
            unit: "分钟",
            previousValue: 20,
            newValue: 35,
            delta: 15
        )
        let resolved = ShareCardPolicy.resolvedBreakthroughs(
            records: [record],
            catalog: catalog,
            celebrationRecordId: record.id,
            celebrationEvent: celebration,
            cachedEvents: []
        )
        XCTAssertEqual(resolved.count, 1)
        XCTAssertEqual(resolved[0].delta, 15)
        XCTAssertEqual(resolved[0].previousValue, 20)

        var context = sampleContext(catalog: catalog, records: [record])
        context.breakthroughs = resolved
        context.pbOutcome = "breakthrough"
        guard case .ready(let model) = ShareCardPolicy.buildSingle(recordId: record.id, context: context) else {
            return XCTFail("expected PB card")
        }
        XCTAssertEqual(model.kind, .singlePB)
        XCTAssertEqual(model.pbDeltaCaption, "比上次最佳多 15 分钟")
        XCTAssertTrue(model.showsPBBadge)
    }

    func testPBDeltaFromCachedHistoryEventsWithoutCelebration() {
        let record = englishRecord(value: 35, breakthrough: true)
        let cached = [
            ShareCardBreakthroughSnapshot(
                recordId: nil,
                activityTypeId: "english_daily",
                unit: "分钟",
                previousValue: 20,
                newValue: 35,
                delta: 15
            )
        ]
        let resolved = ShareCardPolicy.resolvedBreakthroughs(
            records: [record],
            catalog: englishCatalog(),
            cachedEvents: cached
        )
        var context = sampleContext(catalog: englishCatalog(), records: [record])
        context.breakthroughs = resolved
        guard case .ready(let model) = ShareCardPolicy.buildSingle(recordId: record.id, context: context) else {
            return XCTFail("expected PB card from history events")
        }
        XCTAssertEqual(model.pbDeltaCaption, "比上次最佳多 15 分钟")
    }

    func testPBDeltaIsNotInventedFromCurrentBestValue() {
        let record = englishRecord(value: 35, breakthrough: true)
        let resolved = ShareCardPolicy.resolvedBreakthroughs(
            records: [record],
            catalog: englishCatalog(),
            cachedEvents: []
        )
        XCTAssertTrue(resolved.isEmpty)
        var context = sampleContext(catalog: englishCatalog(), records: [record])
        context.breakthroughs = resolved
        guard case .ready(let model) = ShareCardPolicy.buildSingle(recordId: record.id, context: context) else {
            return XCTFail("expected PB badge without invented delta")
        }
        XCTAssertTrue(model.showsPBBadge)
        XCTAssertNil(model.pbDeltaCaption)
    }

    func testOfflineDailyCacheMergesOutboxWithoutDroppingConfirmedRows() throws {
        let cached = [
            sportRecord(id: "piano-1", type: "piano", value: 20, unit: "分钟", at: "2026-12-26T10:00:00+08:00"),
            sportRecord(id: "dance-1", type: "dance", value: nil, unit: nil, at: "2026-12-26T10:10:00+08:00"),
            sportRecord(id: "rope-1", type: "rope", value: 20, unit: "个", at: "2026-12-26T10:20:00+08:00"),
            sportRecord(id: "juggle-1", type: "juggling", value: 12, unit: "个", at: "2026-12-26T10:30:00+08:00"),
            sportRecord(id: "eng-1", type: "english_daily", value: 20, unit: "分钟", at: "2026-12-26T11:00:00+08:00"),
            sportRecord(id: "read-1", type: "reading", value: 30, unit: "分钟", at: "2026-12-26T11:10:00+08:00")
        ]
        let pendingRequest = CreateActivityRecordRequest(
            activityTypeId: "rope",
            value: 40,
            completedAt: "2026-12-26T18:00:00+08:00",
            offline: true,
            outlierConfirmToken: nil,
            planItemId: nil
        )
        let outbox = OutboxRecord(
            id: "ob-1",
            generation: 1,
            sequence: 1,
            method: "POST",
            path: "/activity-records",
            payloadJSON: try JSONEncoder().encode(pendingRequest),
            mediaRelativePath: nil,
            idempotencyKey: "pending-rope",
            dependsOn: nil,
            originalTime: Date(),
            attemptCount: 0,
            nextRetryAt: nil,
            state: "queued",
            jobId: nil,
            lastErrorCode: nil
        )
        let pending = ActivityRecordCachePolicy.pendingRecords(
            from: [outbox],
            catalog: sportCatalog(),
            businessDate: today
        )
        XCTAssertEqual(pending.count, 1)
        XCTAssertEqual(pending[0].id, "local-pending-rope")
        XCTAssertFalse(pending[0].isBreakthrough)

        let merged = ActivityRecordCachePolicy.mergedDailyRecords(
            cached: cached,
            fetched: nil,
            pending: pending,
            businessDate: today
        )
        XCTAssertEqual(Set(merged.map(\.activityTypeId)), ["piano", "dance", "rope", "juggling", "english_daily", "reading"])
        XCTAssertEqual(merged.filter { $0.activityTypeId == "rope" }.count, 2)
        XCTAssertTrue(merged.contains(where: { $0.id == "piano-1" && $0.value == 20 }))

        let acknowledged = OutboxRecord(
            id: "ob-2",
            generation: 1,
            sequence: 2,
            method: "POST",
            path: "/activity-records",
            payloadJSON: try JSONEncoder().encode(pendingRequest),
            mediaRelativePath: nil,
            idempotencyKey: "acked-rope",
            dependsOn: nil,
            originalTime: Date(),
            attemptCount: 1,
            nextRetryAt: nil,
            state: "acknowledged",
            jobId: nil,
            lastErrorCode: nil
        )
        XCTAssertTrue(
            ActivityRecordCachePolicy.pendingRecords(from: [acknowledged], catalog: sportCatalog(), businessDate: today).isEmpty
        )
    }

    func testOfflineSummaryKeepsMinutesWhenCacheIsPresent() {
        let records = [
            sportRecord(id: "piano-1", type: "piano", value: 20, unit: "分钟", at: "2026-12-26T10:00:00+08:00"),
            sportRecord(id: "piano-2", type: "piano", value: 20, unit: "分钟", at: "2026-12-26T10:05:00+08:00"),
            sportRecord(id: "dance-1", type: "dance", value: nil, unit: nil, at: "2026-12-26T10:10:00+08:00"),
            sportRecord(id: "rope-1", type: "rope", value: 20, unit: "个", at: "2026-12-26T10:20:00+08:00"),
            sportRecord(id: "juggle-1", type: "juggling", value: 12, unit: "个", at: "2026-12-26T10:30:00+08:00"),
            sportRecord(id: "eng-1", type: "english_daily", value: 20, unit: "分钟", at: "2026-12-26T11:00:00+08:00"),
            sportRecord(id: "read-1", type: "reading", value: 30, unit: "分钟", at: "2026-12-26T11:10:00+08:00")
        ].map { ShareCardPolicy.recordSnapshot(from: $0) }
        var context = sampleContext(catalog: sportShareCatalog(), records: records)
        context.planItems = [
            ShareCardPlanItemSnapshot(activityTypeId: "english_daily", code: "english_daily", name: "英语", status: "completed", source: .mandatory),
            ShareCardPlanItemSnapshot(activityTypeId: "reading", code: "reading", name: "阅读", status: "completed", source: .mandatory)
        ]
        guard case .ready(let model) = ShareCardPolicy.buildDaily(date: today, context: context) else {
            return XCTFail("expected offline summary from cache")
        }
        XCTAssertEqual(model.items.count, 6)
        XCTAssertEqual(model.items.first(where: { $0.name == "钢琴" })?.score.valueText, "40")
        XCTAssertEqual(model.items.first(where: { $0.name == "跳绳" })?.score.valueText, "20")
        XCTAssertEqual(model.items.first(where: { $0.name == "英语" })?.score.valueText, "20")
        XCTAssertEqual(model.items.first(where: { $0.name == "阅读" })?.score.valueText, "30")
        XCTAssertNotEqual(model.items.first(where: { $0.name == "英语" })?.score.completionText, "已完成")
    }

    func testPlanCompletePromptStaysVisibleUntilAcknowledged() {
        let first = ShareCardPolicy.planCompletePromptVisibility(
            plannedCount: 2,
            status: "completed",
            serverConfirmed: true,
            alreadyPrompted: false,
            currentlyVisible: false,
            planState: "planned"
        )
        XCTAssertTrue(first.showPrompt)
        XCTAssertTrue(first.showBackfill)

        let refreshWhileVisible = ShareCardPolicy.planCompletePromptVisibility(
            plannedCount: 2,
            status: "completed",
            serverConfirmed: true,
            alreadyPrompted: false,
            currentlyVisible: true,
            planState: "planned"
        )
        XCTAssertTrue(refreshWhileVisible.showPrompt)

        let afterSeen = ShareCardPolicy.planCompletePromptVisibility(
            plannedCount: 2,
            status: "completed",
            serverConfirmed: true,
            alreadyPrompted: true,
            currentlyVisible: false,
            planState: "planned"
        )
        XCTAssertFalse(afterSeen.showPrompt)
        XCTAssertTrue(afterSeen.showBackfill)
    }

    func testPreviewStacksWhenPortraitWidthIsBelow888() {
        XCTAssertFalse(ShareCardPolicy.previewUsesSideBySide(availableWidth: 802, availableHeight: 1162))
        XCTAssertFalse(ShareCardPolicy.previewUsesSideBySide(availableWidth: 1000, availableHeight: 1344))
        XCTAssertTrue(ShareCardPolicy.previewUsesSideBySide(availableWidth: 1162, availableHeight: 802))
        XCTAssertFalse(ShareCardPolicy.previewUsesSideBySide(availableWidth: 1162, availableHeight: 580))
        XCTAssertEqual(ShareCardPolicy.exportPNGMaxBytes, 1_048_576)
        XCTAssertEqual(ShareCardPolicy.saveSuccessToast, "已存到相册啦！")
        XCTAssertEqual(ShareCardPolicy.planCompletePrompt, "今天的小计划都完成啦！")
    }

    private func englishRecord(value: Int, breakthrough: Bool) -> ShareCardRecordSnapshot {
        ShareCardRecordSnapshot(
            id: "r-english-35",
            activityTypeId: "english_daily",
            value: value,
            unit: "分钟",
            completedAt: "2026-12-26T15:40:00+08:00",
            businessDate: today,
            source: "plan",
            isBreakthrough: breakthrough,
            version: 1
        )
    }

    private func englishCatalog() -> [ShareCardCatalogType] {
        [
            ShareCardCatalogType(
                id: "english_daily",
                code: "english_daily",
                name: "英语",
                category: "interest",
                iconKey: "english_daily",
                metricType: "minutes",
                unit: "分钟",
                pbEnabled: true,
                isPreset: true,
                isActive: true
            )
        ]
    }

    private func sportCatalog() -> [ActivityTypeDTO] {
        [
            ActivityTypeDTO(id: "piano", code: "piano", name: "钢琴", category: "interest", iconKey: "piano", metricType: "minutes", unit: "分钟", pbEnabled: true, softLimit: nil, hardLimit: nil, isPreset: true, isActive: true, version: 1),
            ActivityTypeDTO(id: "dance", code: "dance", name: "舞蹈", category: "interest", iconKey: "dance", metricType: "completion", unit: nil, pbEnabled: false, softLimit: nil, hardLimit: nil, isPreset: true, isActive: true, version: 1),
            ActivityTypeDTO(id: "rope", code: "rope", name: "跳绳", category: "sport", iconKey: "rope", metricType: "count", unit: "个", pbEnabled: true, softLimit: nil, hardLimit: nil, isPreset: true, isActive: true, version: 1),
            ActivityTypeDTO(id: "juggling", code: "juggling", name: "颠球", category: "sport", iconKey: "soccer", metricType: "count", unit: "个", pbEnabled: true, softLimit: nil, hardLimit: nil, isPreset: true, isActive: true, version: 1),
            ActivityTypeDTO(id: "english_daily", code: "english_daily", name: "英语", category: "interest", iconKey: "english_daily", metricType: "minutes", unit: "分钟", pbEnabled: true, softLimit: nil, hardLimit: nil, isPreset: true, isActive: true, version: 1),
            ActivityTypeDTO(id: "reading", code: "reading", name: "阅读", category: "interest", iconKey: "reading", metricType: "minutes", unit: "分钟", pbEnabled: true, softLimit: nil, hardLimit: nil, isPreset: true, isActive: true, version: 1)
        ]
    }

    private func sportShareCatalog() -> [ShareCardCatalogType] {
        sportCatalog().map(ShareCardPolicy.catalogType(from:))
    }

    private func sportRecord(id: String, type: String, value: Int?, unit: String?, at: String) -> ActivityRecordDTO {
        ActivityRecordDTO(
            id: id,
            activityTypeId: type,
            name: nil,
            value: value,
            unit: unit,
            completedAt: at,
            businessDate: today,
            source: "extra",
            isBreakthrough: false,
            version: 1
        )
    }

    private func sampleContext(catalog: [ShareCardCatalogType], records: [ShareCardRecordSnapshot]) -> ShareCardBuildContext {
        ShareCardBuildContext(
            today: today,
            catalog: catalog,
            records: records,
            checkIn: ShareCardCheckInSnapshot(
                status: "completed",
                plannedCount: 2,
                completedCount: 2,
                streakDays: 2,
                serverConfirmed: true
            )
        )
    }
}
