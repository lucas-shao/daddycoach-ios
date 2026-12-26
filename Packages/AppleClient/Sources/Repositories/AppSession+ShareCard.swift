import Algorithms
import Domain
import Foundation
import UIKit
import Wire

public struct ShareCardPresentation: Identifiable, Equatable {
    public var id: String
    public var intent: ShareCardIntent
    public var model: ShareCardModel
    public var unavailableMessage: String?

    public init(id: String = UUID().uuidString, intent: ShareCardIntent, model: ShareCardModel, unavailableMessage: String? = nil) {
        self.id = id
        self.intent = intent
        self.model = model
        self.unavailableMessage = unavailableMessage
    }
}

extension AppSession {
    public var shareCatalog: [ShareCardCatalogType] {
        let catalog = activityTypeCatalog.isEmpty ? activityTypes : activityTypeCatalog
        return catalog.map(ShareCardPolicy.catalogType(from:))
    }

    public func presentSingleShareCard(
        record: ActivityRecordDTO,
        confirmation: ShareCardConfirmation = .confirmed,
        detail: CheckInDetailDTO? = nil
    ) {
        Task { @MainActor in
            await refreshBreakthroughCacheIfNeeded(records: [record])
            let snapshot = ShareCardPolicy.recordSnapshot(from: record, confirmation: confirmation)
            presentShareCard(
                intent: .single(recordId: record.id, businessDate: record.businessDate),
                extraRecords: [snapshot],
                detail: detail
            )
        }
    }

    public func presentDailyShareCard(date: BusinessDate, detail: CheckInDetailDTO? = nil, records: [ActivityRecordDTO] = []) {
        Task { @MainActor in
            let source = records.isEmpty ? mergedRecords(for: date) : records
            await refreshBreakthroughCacheIfNeeded(records: source)
            presentShareCard(
                intent: .daily(businessDate: date),
                extraRecords: source.map { ShareCardPolicy.recordSnapshot(from: $0, confirmation: confirmation(for: $0)) },
                detail: detail
            )
        }
    }

    public func presentShareCard(
        intent: ShareCardIntent,
        extraRecords: [ShareCardRecordSnapshot] = [],
        detail: CheckInDetailDTO? = nil
    ) {
        audio.stopPlayback()
        if overlay != nil {
            shareCardReturnOverlay = overlay
            overlay = nil
            suppressCelebrationAutoPlay = true
        }
        let context = makeShareCardContext(intent: intent, extraRecords: extraRecords, detail: detail)
        let result: ShareCardBuildResult
        switch intent {
        case .single(let recordId, _):
            result = ShareCardPolicy.buildSingle(recordId: recordId, context: context)
        case .daily(let date):
            result = ShareCardPolicy.buildDaily(date: date, context: context)
        }
        switch result {
        case .ready(let model):
            shareCardPresentation = ShareCardPresentation(intent: intent, model: model)
        case .unavailable(let reason):
            banner = unavailableCopy(reason)
        }
    }

    public func dismissShareCard() {
        shareCardPresentation = nil
        if let restored = shareCardReturnOverlay {
            overlay = restored
            shareCardReturnOverlay = nil
        }
    }

    public func markPlanCompletePromptSeen(for date: BusinessDate) {
        UserDefaults.standard.set(true, forKey: ShareCardPolicy.promptStorageKey(businessDate: date))
        planCompletePromptVisible = false
    }

    public func acknowledgePlanCompletePromptIfNeeded() {
        guard planCompletePromptVisible else { return }
        let date = home?.businessDate ?? bootstrap?.serverBusinessDate ?? BusinessCalendar.businessDate(from: Date())
        markPlanCompletePromptSeen(for: date)
    }

    public func refreshPlanCompletePrompt() {
        guard let home else {
            planCompletePromptVisible = false
            planCompleteBackfillVisible = false
            return
        }
        let planned = home.checkIn.plannedCount ?? 0
        let confirmed = lastActivityHint != ProductCopy.offlinePB
        let key = ShareCardPolicy.promptStorageKey(businessDate: home.businessDate)
        let already = UserDefaults.standard.bool(forKey: key)
        let visibility = ShareCardPolicy.planCompletePromptVisibility(
            plannedCount: planned,
            status: home.checkIn.status,
            serverConfirmed: confirmed,
            alreadyPrompted: already,
            currentlyVisible: planCompletePromptVisible,
            planState: home.plan.state
        )
        planCompletePromptVisible = visibility.showPrompt
        planCompleteBackfillVisible = visibility.showBackfill
    }

    public func rememberOfflineShareRecord(_ request: CreateActivityRecordRequest, key: String) {
        let today = home?.businessDate ?? bootstrap?.serverBusinessDate ?? BusinessCalendar.businessDate(from: Date())
        let catalog = activityTypeCatalog.isEmpty ? activityTypes : activityTypeCatalog
        let type = catalog.first(where: { $0.id == request.activityTypeId || $0.code == request.activityTypeId })
        let record = ActivityRecordDTO(
            id: "local-\(key)",
            activityTypeId: request.activityTypeId,
            name: type?.name,
            value: request.value,
            unit: type?.unit,
            completedAt: request.completedAt,
            businessDate: today,
            source: request.planItemId == nil ? "extra" : "plan",
            isBreakthrough: false,
            version: 1
        )
        localPendingActivityRecords.removeAll { $0.id == record.id }
        localPendingActivityRecords.append(record)
        todayActivityRecords = RecordPresentationPolicy.upserting(todayActivityRecords, record: record)
    }

    public func mergedTodayRecords() -> [ActivityRecordDTO] {
        let today = home?.businessDate ?? bootstrap?.serverBusinessDate ?? BusinessCalendar.businessDate(from: Date())
        return mergedRecords(for: today)
    }

    public func mergedRecords(for date: BusinessDate) -> [ActivityRecordDTO] {
        let today = home?.businessDate ?? bootstrap?.serverBusinessDate ?? BusinessCalendar.businessDate(from: Date())
        let cached = cachedActivityRecordsByDate[date.iso] ?? []
        let live = date == today ? todayActivityRecords : cached
        return ActivityRecordCachePolicy.mergedDailyRecords(
            cached: cached.isEmpty ? live : cached,
            fetched: live.isEmpty ? nil : live,
            pending: date == today ? pendingShareRecords(for: date) : [],
            businessDate: date
        )
    }

    public func confirmation(for record: ActivityRecordDTO) -> ShareCardConfirmation {
        record.id.hasPrefix("local-") || localPendingActivityRecords.contains(where: { $0.id == record.id })
            ? .offlinePending
            : .confirmed
    }

    func refreshBreakthroughCacheIfNeeded(records: [ActivityRecordDTO]) async {
        let confirmed = records.filter { $0.isBreakthrough && !$0.id.hasPrefix("local-") }
        guard !confirmed.isEmpty else { return }
        let missing = confirmed.contains { record in
            !cachedBreakthroughEvents.contains { event in
                event.recordId == record.id || (event.activityTypeId == record.activityTypeId && event.newValue == record.value)
            }
        }
        guard missing else { return }
        do {
            let bests = try await loadPersonalBests()
            for item in bests {
                let events = (try? await loadPersonalBestEvents(activityTypeId: item.activityTypeId)) ?? item.recentEvents ?? []
                for event in events {
                    if let snapshot = ShareCardPolicy.breakthroughSnapshot(
                        from: event,
                        recordId: event.recordId,
                        activityTypeId: event.activityTypeId ?? item.activityTypeId,
                        unit: event.unit ?? item.unit
                    ) {
                        rememberBreakthrough(snapshot)
                    }
                }
            }
        } catch {
            // 离线沿用已缓存的突破事件，不反推当前最佳成绩。
        }
    }

    private func makeShareCardContext(
        intent: ShareCardIntent,
        extraRecords: [ShareCardRecordSnapshot],
        detail: CheckInDetailDTO? = nil
    ) -> ShareCardBuildContext {
        let today = home?.businessDate ?? bootstrap?.serverBusinessDate ?? BusinessCalendar.businessDate(from: Date())
        let date: BusinessDate
        switch intent {
        case .single(_, let businessDate), .daily(let businessDate):
            date = businessDate
        }
        var records = extraRecords
        records.append(contentsOf: mergedRecords(for: date).map {
            ShareCardPolicy.recordSnapshot(from: $0, confirmation: confirmation(for: $0))
        })
        if let detail {
            records.append(contentsOf: detail.activities.compactMap { activity in
                guard let typeId = activity.activityTypeId else { return nil }
                return ShareCardRecordSnapshot(
                    id: activity.id,
                    activityTypeId: typeId,
                    name: activity.name,
                    value: activity.value,
                    unit: activity.unit,
                    completedAt: activity.completedAt ?? "",
                    businessDate: activity.businessDate ?? date,
                    source: activity.source ?? "extra",
                    isBreakthrough: activity.isBreakthrough ?? false,
                    version: activity.version ?? 1
                )
            })
        }

        let checkInSource = detail?.checkIn ?? (date == today ? home?.checkIn : nil)
        let pendingToday = date == today && (!pendingShareRecords(for: today).isEmpty || lastActivityHint == ProductCopy.offlinePB)
        let checkIn = checkInSource.map {
            ShareCardCheckInSnapshot(
                status: $0.status,
                plannedCount: $0.plannedCount,
                completedCount: $0.completedCount,
                streakDays: $0.streakDays,
                serverConfirmed: !pendingToday
            )
        }

        var planItems: [ShareCardPlanItemSnapshot] = []
        if let detail {
            planItems += detail.mandatory.map {
                ShareCardPlanItemSnapshot(code: "", name: $0.name, status: $0.status, source: .mandatory)
            }
            planItems += detail.optional.map {
                ShareCardPlanItemSnapshot(code: "", name: $0.name, status: $0.status, source: .optional)
            }
        } else if date == today, let home {
            planItems += home.plan.mandatory.map {
                ShareCardPlanItemSnapshot(activityTypeId: $0.activityTypeId, code: $0.code, name: $0.name, status: $0.status, source: .mandatory)
            }
            planItems += home.plan.optional.map {
                ShareCardPlanItemSnapshot(activityTypeId: $0.activityTypeId, code: $0.code, name: $0.name, status: $0.status, source: .optional)
            }
        }

        let snapshots = ShareCardPolicy.deduplicated(records)
        var cached = cachedBreakthroughEvents
        if let event = celebration?.breakthroughEvent, let record = celebration?.record, record.businessDate == date,
           let snapshot = ShareCardPolicy.breakthroughSnapshot(
            from: event,
            recordId: record.id,
            activityTypeId: record.activityTypeId,
            unit: record.unit ?? event.unit
           ) {
            cached.append(snapshot)
        }
        let breakthroughs = ShareCardPolicy.resolvedBreakthroughs(
            records: snapshots,
            catalog: shareCatalog,
            celebrationRecordId: celebration?.record.id,
            celebrationEvent: celebration?.record.businessDate == date ? celebration?.breakthroughEvent : nil,
            cachedEvents: cached
        )

        let summaryComplete: Bool
        if case .daily = intent {
            if date == today {
                summaryComplete = home != nil || detail != nil || !records.isEmpty
            } else {
                summaryComplete = detail != nil || !records.isEmpty
            }
        } else {
            summaryComplete = true
        }

        let selectedId: String? = {
            if case .single(let recordId, _) = intent { return recordId }
            return nil
        }()
        let selected = snapshots.first(where: { $0.id == selectedId })
        let pbOutcome: String? = {
            guard let selected else { return nil }
            if celebration?.record.id == selected.id { return celebration?.pbOutcome }
            return selected.isBreakthrough ? PBOutcome.breakthrough.rawValue : nil
        }()

        return ShareCardBuildContext(
            today: today,
            catalog: shareCatalog,
            records: records,
            checkIn: checkIn,
            planItems: planItems,
            breakthroughs: breakthroughs,
            summaryDataComplete: summaryComplete,
            pbOutcome: pbOutcome
        )
    }

    private func unavailableCopy(_ reason: ShareCardUnavailableReason) -> String {
        switch reason {
        case .summaryIncomplete:
            return ShareCardPolicy.incompleteSummaryCopy
        case .summaryEmpty:
            return "这一天还没有可分享的完成记录"
        case .typeInactive, .typeOutOfScope, .unsafeName, .recordDeleted, .recordMissing:
            return "这条记录现在不能生成打卡图"
        }
    }
}
