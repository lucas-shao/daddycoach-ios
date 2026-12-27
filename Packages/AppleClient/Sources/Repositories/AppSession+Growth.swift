import Algorithms
import Domain
import Foundation
import Wire

extension AppSession {
    public func refreshActivityTypeCatalog() async {
        await refreshActivityTypes()
    }

    public func createCustomActivityType(name: String, iconKey: String, metricType: String, unit: String?) async -> String? {
        let catalog = activityTypeCatalog.isEmpty ? activityTypes : activityTypeCatalog
        if let message = ActivityTypePolicy.validateName(name, existing: catalog) {
            return message
        }
        if !ActivityTypePolicy.canCreateCustom(catalog) {
            return ActivityTypePolicy.createLimitMessage()
        }
        let resolvedUnit = ActivityTypePolicy.unit(for: metricType, preferred: unit)
        let body = CreateActivityTypeRequest(
            name: ActivityTypePolicy.trimmedName(name),
            iconKey: iconKey,
            metricType: metricType,
            unit: resolvedUnit
        )
        do {
            let delivery = try await authorizedClient().send(
                try Endpoints.createActivityType(body),
                idempotencyKey: UUID().uuidString
            )
            if case .finished = delivery {
                await refreshManagedActivitySurfaces()
                return nil
            }
            return ActivityTypeErrorPolicy.genericFailure
        } catch {
            return ActivityTypeErrorPolicy.userMessage(for: error)
        }
    }

    public func patchActivityType(
        id: String,
        version: Int,
        name: String? = nil,
        iconKey: String? = nil,
        sortOrder: Int? = nil,
        metricType: String? = nil,
        unit: String? = nil,
        isActive: Bool? = nil,
        removeFutureItems: Bool? = nil
    ) async -> String? {
        if let name {
            let catalog = activityTypeCatalog.isEmpty ? activityTypes : activityTypeCatalog
            if let message = ActivityTypePolicy.validateName(name, existing: catalog, excludingId: id) {
                return message
            }
        }
        let body = PatchActivityTypeRequest(
            version: version,
            name: name.map(ActivityTypePolicy.trimmedName),
            iconKey: iconKey,
            sortOrder: sortOrder,
            metricType: metricType,
            unit: unit,
            isActive: isActive,
            removeFutureItems: removeFutureItems
        )
        do {
            let delivery = try await authorizedClient().send(
                try Endpoints.patchActivityType(id: id, body: body),
                idempotencyKey: UUID().uuidString
            )
            if case .finished = delivery {
                await refreshManagedActivitySurfaces()
                return nil
            }
            return ActivityTypeErrorPolicy.genericFailure
        } catch {
            return ActivityTypeErrorPolicy.userMessage(for: error)
        }
    }

    public func deleteActivityType(id: String, version: Int) async -> String? {
        do {
            let delivery = try await authorizedClient().send(
                Endpoints.deleteActivityType(id: id, version: version),
                idempotencyKey: UUID().uuidString
            )
            if case .finished = delivery {
                await refreshManagedActivitySurfaces()
                return nil
            }
            return ActivityTypeErrorPolicy.genericFailure
        } catch {
            return ActivityTypeErrorPolicy.userMessage(for: error)
        }
    }

    private func refreshManagedActivitySurfaces() async {
        await refreshActivityTypes()
        invalidateWeeklyPlanCache()
        await refreshCachedWeeklyPlans()
        await refreshHome()
    }

    public func loadCheckInMonth(_ month: YearMonth) async throws -> CheckInMonthDTO {
        if let existing = checkInMonthTasks[month.iso] {
            return try await existing.value
        }
        let task = Task { @MainActor in
            try await self.fetchCheckInMonth(month)
        }
        let token = UUID()
        checkInMonthTasks[month.iso] = task
        checkInMonthTaskTokens[month.iso] = token
        defer {
            if checkInMonthTaskTokens[month.iso] == token {
                checkInMonthTasks[month.iso] = nil
                checkInMonthTaskTokens[month.iso] = nil
            }
        }
        let dto = try await task.value
        cachedCheckInMonths[month.iso] = dto
        return dto
    }

    private func fetchCheckInMonth(_ month: YearMonth) async throws -> CheckInMonthDTO {
        let delivery = try await authorizedClient().send(Endpoints.checkIns(month: month), idempotencyKey: nil)
        guard case .finished(let dto) = delivery else {
            throw APIError.decoding("check-in month missing")
        }
        return dto
    }

    public func loadCheckInDetail(date: BusinessDate) async throws -> CheckInDetailDTO {
        if let existing = checkInDetailTasks[date.iso] {
            return try await existing.value
        }
        let generation = (checkInDetailGenerations[date.iso] ?? 0) + 1
        checkInDetailGenerations[date.iso] = generation
        let task = Task { @MainActor in
            try await self.fetchCheckInDetail(date: date)
        }
        let token = UUID()
        checkInDetailTasks[date.iso] = task
        checkInDetailTaskTokens[date.iso] = token
        defer {
            if checkInDetailTaskTokens[date.iso] == token {
                checkInDetailTasks[date.iso] = nil
                checkInDetailTaskTokens[date.iso] = nil
            }
        }
        let detail = try await task.value
        if checkInDetailGenerations[date.iso] == generation {
            cachedCheckInDetails[date.iso] = detail
        }
        return detail
    }

    public func prefetchAdjacentCheckInDetails(around date: BusinessDate) {
        for adjacent in ClientPerformancePolicy.adjacentBusinessDates(around: date) {
            if cachedCheckInDetails[adjacent.iso] != nil || checkInDetailTasks[adjacent.iso] != nil {
                continue
            }
            Task { @MainActor in
                _ = try? await self.loadCheckInDetail(date: adjacent)
            }
        }
    }

    private func fetchCheckInDetail(date: BusinessDate) async throws -> CheckInDetailDTO {
        let delivery = try await authorizedClient().send(Endpoints.checkIn(date: date), idempotencyKey: nil)
        guard case .finished(let detail) = delivery else {
            throw APIError.decoding("check-in detail missing")
        }
        var sanitized = sanitizedCheckInDetail(detail)
        let catalog = activityTypeCatalog.isEmpty ? activityTypes : activityTypeCatalog
        if ClientPerformancePolicy.shouldBackfillDayActivities(sanitized.activities) {
            let dayRecords = (try? await loadActivityRecords(activityTypeId: nil, from: date.iso, to: date.iso)) ?? []
            sanitized.activities = GrowthDailyDetailPolicy.enrichActivities(
                sanitized.activities,
                records: dayRecords,
                catalog: catalog
            )
        } else {
            sanitized.activities = GrowthDailyDetailPolicy.enrichActivities(
                sanitized.activities,
                records: [],
                catalog: catalog
            )
        }
        if ClientPerformancePolicy.shouldFetchDadNoteFallback(dadNote: sanitized.dadNote) {
            if let noteDelivery = try? await authorizedClient().send(Endpoints.dadNote(date: date), idempotencyKey: nil),
               case .finished(let envelope) = noteDelivery,
               let note = envelope.note {
                sanitized.dadNote = note
            }
        }
        if let reasons = sanitized.incompleteReasons {
            sanitized.incompleteReasons = reasons.map(\.sanitizedForDisplay)
        } else if let home, home.businessDate == date {
            sanitized.incompleteReasons = home.incompleteReasons.map(\.sanitizedForDisplay)
        }
        if ClientPerformancePolicy.shouldFetchHomeForDayDetail(incompleteReasons: detail.incompleteReasons) {
            if let homeDelivery = try? await authorizedClient().send(Endpoints.home(date: date), idempotencyKey: nil),
               case .finished(let fetchedHome) = homeDelivery {
                sanitized.incompleteReasons = fetchedHome.incompleteReasons.map(\.sanitizedForDisplay)
            }
        }
        return sanitized
    }

    public func loadActivityHistory(activityTypeId: String?) async throws -> [ActivityRecordDTO] {
        let today = home?.businessDate ?? bootstrap?.serverBusinessDate ?? BusinessCalendar.businessDate(from: Date())
        let window = ActivityHistoryPolicy.window(endingOn: today)
        var items: [ActivityRecordDTO] = []
        var cursor: String?
        var pages = 0
        repeat {
            let delivery = try await authorizedClient().send(
                Endpoints.activityRecords(
                    activityTypeId: activityTypeId,
                    from: window.from.iso,
                    to: window.to.iso,
                    limit: ActivityHistoryPolicy.pageLimit,
                    cursor: cursor
                ),
                idempotencyKey: nil
            )
            guard case .finished(let page) = delivery else { break }
            items.append(contentsOf: page.items)
            cursor = page.nextCursor
            pages += 1
        } while cursor != nil && pages < ActivityHistoryPolicy.maxPages
        let visible = ActivityHistoryPolicy.sorted(
            ActivityVisibilityPolicy.visibleRecords(items, catalog: activityTypeCatalog.isEmpty ? activityTypes : activityTypeCatalog)
        )
        if activityTypeId == nil {
            persistFetchedActivityRecordsByDay(visible, from: window.from.iso, to: window.to.iso)
        }
        return visible
    }

    public func correctActivityRecord(id: String, version: Int, value: Int?, outlierConfirmToken: String? = nil) async -> (String?, String?) {
        let body = PatchActivityRecordRequest(version: version, value: value, outlierConfirmToken: outlierConfirmToken)
        do {
            let delivery = try await authorizedClient().send(
                try Endpoints.patchActivityRecord(id: id, body: body),
                idempotencyKey: UUID().uuidString
            )
            if case .finished(let response) = delivery {
                persistActivityRecordMutation(response.record)
                applyRecordMetricsFromSave(response)
                await invalidateBreakthroughCache(activityTypeId: response.record.activityTypeId)
                await refreshHome()
                await refreshBreakthroughEvents(activityTypeId: response.record.activityTypeId)
                await refreshPersonalBestsQuietly()
                return (nil, nil)
            }
            return (ActivityRecordMutationErrorPolicy.genericFailure, nil)
        } catch {
            if let token = ActivityRecordMutationErrorPolicy.outlierToken(from: error) {
                return (ActivityRecordMutationErrorPolicy.userMessage(for: error), token)
            }
            return (ActivityRecordMutationErrorPolicy.userMessage(for: error), nil)
        }
    }

    public func deleteActivityRecord(id: String, version: Int) async -> String? {
        do {
            let delivery = try await authorizedClient().send(
                Endpoints.deleteActivityRecord(id: id, version: version),
                idempotencyKey: UUID().uuidString
            )
            if case .finished = delivery {
                let typeId = todayActivityRecords.first(where: { $0.id == id })?.activityTypeId
                    ?? cachedActivityRecordsByDate.values.flatMap { $0 }.first(where: { $0.id == id })?.activityTypeId
                persistActivityRecordDeletion(id: id, businessDate: todayActivityRecords.first(where: { $0.id == id })?.businessDate)
                if let typeId {
                    await invalidateBreakthroughCache(activityTypeId: typeId)
                    await refreshBreakthroughEvents(activityTypeId: typeId)
                    cachedRecordMetrics.removeValue(forKey: typeId)
                }
                await refreshHome()
                await refreshPersonalBestsQuietly()
                return nil
            }
            return ActivityRecordMutationErrorPolicy.genericFailure
        } catch {
            return ActivityRecordMutationErrorPolicy.userMessage(for: error)
        }
    }

    public func loadPersonalBests() async throws -> [PersonalBestItemDTO] {
        if let existing = personalBestsTask {
            return try await existing.value
        }
        let task = Task { @MainActor in
            try await self.fetchPersonalBests()
        }
        personalBestsTask = task
        defer { personalBestsTask = nil }
        let items = try await task.value
        cachedPersonalBests = items
        return items
    }

    public func prefetchPersonalBests() async {
        if cachedPersonalBests != nil {
            Task { @MainActor in
                _ = try? await self.loadPersonalBests()
            }
            return
        }
        _ = try? await loadPersonalBests()
    }

    private func fetchPersonalBests() async throws -> [PersonalBestItemDTO] {
        let delivery = try await authorizedClient().send(Endpoints.personalBests(), idempotencyKey: nil)
        guard case .finished(let page) = delivery else {
            throw APIError.decoding("personal bests missing")
        }
        return page.items
    }

    public func loadPersonalBestEvents(activityTypeId: String) async throws -> [BreakthroughEventDTO] {
        if activityTypeId.isEmpty {
            let bests = try await loadPersonalBests()
            var merged: [BreakthroughEventDTO] = []
            for item in bests {
                let events = (try? await loadPersonalBestEvents(activityTypeId: item.activityTypeId)) ?? item.recentEvents ?? []
                merged.append(contentsOf: PersonalBestPolicy.attachingType(
                    events,
                    activityTypeId: item.activityTypeId,
                    name: item.name,
                    unit: item.unit
                ))
            }
            return PersonalBestPolicy.sortedEvents(merged)
        }
        let delivery = try await authorizedClient().send(
            Endpoints.personalBestEvents(typeId: activityTypeId),
            idempotencyKey: nil
        )
        guard case .finished(let page) = delivery else {
            throw APIError.decoding("personal best events missing")
        }
        let catalog = activityTypeCatalog.isEmpty ? activityTypes : activityTypeCatalog
        let type = catalog.first(where: { $0.id == activityTypeId })
        return PersonalBestPolicy.sortedEvents(
            PersonalBestPolicy.attachingType(
                page.items,
                activityTypeId: activityTypeId,
                name: type?.name ?? "",
                unit: type?.unit
            )
        )
    }
}
