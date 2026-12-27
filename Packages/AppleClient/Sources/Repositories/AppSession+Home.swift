import Algorithms
import Domain
import Foundation
import Wire

extension AppSession {
    public var homeCatalog: [ActivityTypeDTO] {
        activityTypeCatalog.isEmpty ? activityTypes : activityTypeCatalog
    }

    public var homeTodayRecords: [ActivityRecordDTO] {
        mergedTodayRecords()
    }

    public var homePlanItems: [HomePlanItemDTO] {
        ActivityVisibilityPolicy.visibleHomeItems(home?.plan.resolvedItems ?? [])
    }

    public func homeRecords(for activityTypeId: String) -> [ActivityRecordDTO] {
        HomeV6Policy.records(for: activityTypeId, in: homeTodayRecords)
    }

    public func homeGroup(for activityTypeId: String, name: String) -> HomeActivityGroup? {
        let records = homeRecords(for: activityTypeId)
        guard !records.isEmpty else { return nil }
        return HomeV6Policy.groupedRecords(records, catalog: homeCatalog).first
            ?? HomeActivityGroup(
                activityTypeId: activityTypeId,
                name: name,
                records: records,
                totalValue: HomeRecordEditPolicy.mergedTotal(records: records),
                showsBreakthrough: HomeRecordEditPolicy.showsBreakthrough(records: records),
                hasPendingRecord: records.contains(where: HomeRecordEditPolicy.isPending)
            )
    }

    public var extraPracticeGroups: [HomeActivityGroup] {
        HomeV6Policy.extraPracticeGroups(
            records: homeTodayRecords,
            planItems: homePlanItems,
            catalog: homeCatalog
        )
    }

    public var hasValidTodayShareRecord: Bool {
        homeTodayRecords.contains { confirmation(for: $0) == .confirmed || confirmation(for: $0) == .offlinePending }
            && !homeTodayRecords.isEmpty
    }

    public func refreshWeekCheckIns() async {
        let today = currentBusinessDate()
        let months = ClientPerformancePolicy.weekCheckInMonths(today: today)
        let collected = await withTaskGroup(of: [CheckInMonthDayDTO].self) { group in
            for month in months {
                group.addTask { @MainActor in
                    (try? await self.loadCheckInMonth(month))?.days ?? []
                }
            }
            var days: [CheckInMonthDayDTO] = []
            for await monthDays in group {
                days.append(contentsOf: monthDays)
            }
            return days
        }
        weekCheckInDays = collected
    }

    public func toggleHomeActivityExpansion(_ activityTypeId: String) {
        if expandedHomeActivityIds.contains(activityTypeId) {
            expandedHomeActivityIds.remove(activityTypeId)
        } else {
            expandedHomeActivityIds.insert(activityTypeId)
        }
    }

    public func openHomeRecordEdit(record: ActivityRecordDTO) {
        if HomeRecordEditPolicy.isPending(record) {
            banner = HomeV6Policy.pendingEditCopy
            return
        }
        let today = home?.businessDate ?? bootstrap?.serverBusinessDate ?? BusinessCalendar.businessDate(from: Date())
        guard HomeRecordEditPolicy.isSameBusinessDay(
            recordDate: record.businessDate,
            today: today,
            now: BusinessCalendar.startOfDay(today)
        ) else {
            banner = HomeV6Policy.dateRolledCopy
            Task { await refreshHome() }
            return
        }
        homeEditOpenedOn = today
        overlay = nil
        navigate(.recordActivityEdit(recordId: record.id))
    }

    private func dismissHomeRecordEdit() {
        overlay = nil
        if case .recordActivityEdit = path.last {
            path.removeLast()
        }
    }

    public func homeRecord(id: String) -> ActivityRecordDTO? {
        homeTodayRecords.first(where: { $0.id == id })
            ?? todayActivityRecords.first(where: { $0.id == id })
    }

    public func saveHomeRecordEdit(
        record: ActivityRecordDTO,
        value: Int?,
        outlierConfirmToken: String?,
        idempotencyKey: String
    ) async -> (message: String?, outlierToken: String?) {
        let todayNow = home?.businessDate ?? bootstrap?.serverBusinessDate ?? BusinessCalendar.businessDate(from: Date())
        let opened = homeEditOpenedOn ?? home?.businessDate ?? todayNow
        guard HomeRecordEditPolicy.isSameBusinessDay(
            recordDate: record.businessDate,
            today: opened,
            now: BusinessCalendar.startOfDay(opened)
        ) else {
            dismissHomeRecordEdit()
            banner = HomeV6Policy.dateRolledCopy
            await refreshHome()
            return (HomeV6Policy.dateRolledCopy, nil)
        }
        if HomeRecordEditPolicy.isPending(record) {
            return (HomeV6Policy.pendingEditCopy, nil)
        }
        let body = PatchActivityRecordRequest(version: record.version, value: value, outlierConfirmToken: outlierConfirmToken)
        do {
            let delivery = try await authorizedClient().send(
                try Endpoints.patchActivityRecord(id: record.id, body: body),
                idempotencyKey: idempotencyKey
            )
            if case .finished(let response) = delivery {
                persistActivityRecordMutation(response.record)
                applyRecordMetricsFromSave(response)
                await invalidateBreakthroughCache(activityTypeId: record.activityTypeId)
                dismissHomeRecordEdit()
                celebration = nil
                await refreshHome()
                await refreshTodayActivityRecords()
                await refreshBreakthroughEvents(activityTypeId: record.activityTypeId)
                _ = try? await loadPersonalBests()
                refreshPlanCompletePrompt()
                await showRecordToast(HomeV6Policy.editSuccessCopy)
                return (nil, nil)
            }
            return (HomeV6Policy.saveFailedCopy, nil)
        } catch {
            if let token = ActivityRecordMutationErrorPolicy.outlierToken(from: error) {
                return (ActivityRecordMutationErrorPolicy.userMessage(for: error), token)
            }
            if PairingErrorPolicy.isTransportFailure(error) {
                return (ActivityRecordMutationErrorPolicy.networkUnavailable, nil)
            }
            return (ActivityRecordMutationErrorPolicy.userMessage(for: error), nil)
        }
    }

    public func deleteHomeRecord(_ record: ActivityRecordDTO) async -> String? {
        let todayNow = home?.businessDate ?? bootstrap?.serverBusinessDate ?? BusinessCalendar.businessDate(from: Date())
        let opened = homeEditOpenedOn ?? home?.businessDate ?? todayNow
        guard HomeRecordEditPolicy.isSameBusinessDay(
            recordDate: record.businessDate,
            today: opened,
            now: BusinessCalendar.startOfDay(opened)
        ) else {
            dismissHomeRecordEdit()
            banner = HomeV6Policy.dateRolledCopy
            await refreshHome()
            return HomeV6Policy.dateRolledCopy
        }
        if HomeRecordEditPolicy.isPending(record) {
            return HomeV6Policy.pendingEditCopy
        }
        do {
            let delivery = try await authorizedClient().send(
                Endpoints.deleteActivityRecord(id: record.id, version: record.version),
                idempotencyKey: UUID().uuidString
            )
            if case .finished = delivery {
                persistActivityRecordDeletion(id: record.id, businessDate: record.businessDate)
                cachedRecordMetrics.removeValue(forKey: record.activityTypeId)
                await invalidateBreakthroughCache(activityTypeId: record.activityTypeId)
                dismissHomeRecordEdit()
                celebration = nil
                await refreshHome()
                await refreshTodayActivityRecords()
                await refreshBreakthroughEvents(activityTypeId: record.activityTypeId)
                _ = try? await loadPersonalBests()
                refreshPlanCompletePrompt()
                return nil
            }
            return HomeV6Policy.saveFailedCopy
        } catch {
            if PairingErrorPolicy.isTransportFailure(error) {
                return ActivityRecordMutationErrorPolicy.networkUnavailable
            }
            return ActivityRecordMutationErrorPolicy.userMessage(for: error)
        }
    }

    func invalidateBreakthroughCache(activityTypeId: String) async {
        cachedBreakthroughEvents.removeAll { $0.activityTypeId == activityTypeId }
        persistCachedBreakthroughEvents()
    }

    func refreshBreakthroughEvents(activityTypeId: String) async {
        do {
            let events = try await loadPersonalBestEvents(activityTypeId: activityTypeId)
            for event in events {
                if let snapshot = ShareCardPolicy.breakthroughSnapshot(
                    from: event,
                    recordId: event.recordId,
                    activityTypeId: event.activityTypeId ?? activityTypeId,
                    unit: event.unit
                ) {
                    rememberBreakthrough(snapshot)
                }
            }
        } catch {
            // 拉取失败时不沿用旧增量。
        }
    }
}
