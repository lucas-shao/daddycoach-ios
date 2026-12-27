import Domain
import Foundation
import Wire

/// 分享卡纯数据映射：白名单、去重、汇总分桶、PB/离线门控与格式化。无网络、无业务写入。
public enum ShareCardPolicy {
    public static let brand = "DaddyCoach"
    public static let canvasWidth: Double = 360
    public static let canvasHeight: Double = 480
    public static let exportScale: Double = 3
    public static let exportPixelWidth = 1080
    public static let exportPixelHeight = 1440
    public static let maxSummaryRows = 6
    public static let allowedPresetCodes: Set<String> = [
        "piano", "dance", "rope", "juggling", "english_daily", "reading"
    ]
    public static let allowedUnits: Set<String> = ["个", "次", "分钟"]
    public static let allowedIconKeys: Set<String> = [
        "piano", "pianokeys", "dance", "rope", "soccer", "juggling",
        "english_daily", "reading",
        "brush", "book", "star", "music", "pencil", "leaf", "heart",
        "flag", "paint", "run", "swim", "bike"
    ]
    public static let incompleteSummaryCopy = "联网后可查看完整记录"
    public static let copySuccessToast = "已复制！去微信群粘贴就好"
    public static let copyFailureToast = "图片没复制成功，再试一次吧。也可以先存到相册。"
    public static let saveSuccessToast = "已存到相册啦！"
    public static let saveDeniedHint = "暂时不能存到相册，可以去设置开启权限，或者直接复制图片。"
    public static let saveFailureToast = "图片没保存成功，再试一次吧。"
    public static let shareFailureToast = "分享没成功，可以复制图片再试试。"
    public static let renderFailureCopy = "打卡图没生成成功，再试一次吧。"
    public static let renderingCopy = "正在生成打卡图…"
    public static let previewHint = "复制图片后，去微信群粘贴就好"
    public static let wechatPasteHint = "去微信 → 打开群聊 → 长按输入框 → 粘贴"
    public static let previewTwoColumnMinWidth: Double = 888
    public static let previewTwoColumnMinHeight: Double = 600
    public static let exportPNGMaxBytes = 1_048_576
    public static let planCompletePrompt = "今天的小计划都完成啦！"
    public static let generateTodayCard = "生成今日打卡图"
    public static let generateDailyCard = "生成当日汇总图"
    public static let generateSingleCard = "生成打卡图"
    public static let compactSingleCard = "打卡图"
    public static let alsoCompletedPlans = "今天的小计划也完成啦"

    public static let forbiddenNameTokens: [String] = [
        "http://", "https://", "www.", ".com", ".cn",
        "学校", "班级", "年级", "二维码", "下载",
        "数学", "英文", "跟读", "单词", "错题", "做题", "今日挑战",
        "dadnote", "avatar"
    ]

    public static func weekdayFullLabel(_ date: BusinessDate) -> String {
        ["星期一", "星期二", "星期三", "星期四", "星期五", "星期六", "星期日"][BusinessCalendar.isoWeekday(date) - 1]
    }

    public static func dateLabel(_ date: BusinessDate) -> String {
        String(format: "%04d.%02d.%02d · %@", date.year, date.month, date.day, weekdayFullLabel(date))
    }

    public static func isHistorical(_ date: BusinessDate, today: BusinessDate) -> Bool {
        date != today
    }

    public static func promptStorageKey(businessDate: BusinessDate) -> String {
        "shareCard.planCompletePrompt.\(businessDate.iso)"
    }

    public static func shouldShowPlanCompletePrompt(
        plannedCount: Int,
        status: String,
        serverConfirmed: Bool,
        alreadyPrompted: Bool,
        planState: String
    ) -> Bool {
        guard serverConfirmed else { return false }
        guard !alreadyPrompted else { return false }
        guard plannedCount > 0 else { return false }
        guard status == CheckInStatus.completed.rawValue else { return false }
        if planState == PlanState.rest.rawValue || planState == PlanState.unplanned.rawValue {
            return false
        }
        return true
    }

    public static func shouldKeepPlanCompleteBackfill(
        plannedCount: Int,
        status: String,
        serverConfirmed: Bool
    ) -> Bool {
        serverConfirmed && plannedCount > 0 && status == CheckInStatus.completed.rawValue
    }

    /// 首次全完成轻提示：展示后在当次停留期间保持可见；确认已看过之后，刷新/重入只保留补生成入口。
    public static func planCompletePromptVisibility(
        plannedCount: Int,
        status: String,
        serverConfirmed: Bool,
        alreadyPrompted: Bool,
        currentlyVisible: Bool,
        planState: String
    ) -> (showPrompt: Bool, showBackfill: Bool) {
        let backfill = shouldKeepPlanCompleteBackfill(
            plannedCount: plannedCount,
            status: status,
            serverConfirmed: serverConfirmed
        )
        if shouldShowPlanCompletePrompt(
            plannedCount: plannedCount,
            status: status,
            serverConfirmed: serverConfirmed,
            alreadyPrompted: alreadyPrompted,
            planState: planState
        ) {
            return (true, backfill)
        }
        if currentlyVisible && backfill && !alreadyPrompted {
            return (true, backfill)
        }
        return (false, backfill)
    }

    public static func previewUsesSideBySide(availableWidth: Double, availableHeight: Double) -> Bool {
        availableWidth >= previewTwoColumnMinWidth
            && availableHeight >= previewTwoColumnMinHeight
            && availableWidth >= availableHeight
    }

    public static func canOfferSingleEntry(
        record: ShareCardRecordSnapshot,
        catalog: [ShareCardCatalogType]
    ) -> Bool {
        switch resolveType(for: record, catalog: catalog) {
        case .success:
            return !record.isDeleted
        case .failure:
            return false
        }
    }

    public static func canOfferSummaryEntry(records: [ShareCardRecordSnapshot], catalog: [ShareCardCatalogType], planItems: [ShareCardPlanItemSnapshot]) -> Bool {
        let eligible = eligibleRecords(records, catalog: catalog)
        if !eligible.isEmpty { return true }
        return planItems.contains { $0.status == PlanItemStatus.completed.rawValue && isPlanItemInScope($0, catalog: catalog) }
    }

    public static func latestRecordId(in records: [ShareCardRecordSnapshot]) -> String? {
        records
            .filter { !$0.isDeleted }
            .sorted { lhs, rhs in
                if lhs.completedAt != rhs.completedAt { return lhs.completedAt > rhs.completedAt }
                return lhs.id > rhs.id
            }
            .first?
            .id
    }

    public static func showsPersistentShareButton(
        record: ShareCardRecordSnapshot,
        latestId: String?,
        catalog: [ShareCardCatalogType]
    ) -> Bool {
        guard record.id == latestId else { return false }
        guard record.confirmation == .confirmed || record.confirmation == .offlinePending else { return false }
        return canOfferSingleEntry(record: record, catalog: catalog)
    }

    public static func catalogType(from dto: ActivityTypeDTO) -> ShareCardCatalogType {
        ShareCardCatalogType(
            id: dto.id,
            code: dto.code,
            name: dto.name,
            category: dto.category,
            iconKey: dto.iconKey,
            metricType: dto.metricType,
            unit: dto.unit,
            pbEnabled: dto.pbEnabled,
            isPreset: dto.isPreset,
            isActive: dto.isActive
        )
    }

    public static func recordSnapshot(
        from dto: ActivityRecordDTO,
        confirmation: ShareCardConfirmation = .confirmed,
        isDeleted: Bool = false
    ) -> ShareCardRecordSnapshot {
        ShareCardRecordSnapshot(
            id: dto.id,
            activityTypeId: dto.activityTypeId,
            name: dto.name,
            value: dto.value,
            unit: dto.unit,
            completedAt: dto.completedAt,
            businessDate: dto.businessDate,
            source: dto.source,
            isBreakthrough: dto.isBreakthrough,
            version: dto.version,
            confirmation: confirmation,
            isDeleted: isDeleted
        )
    }

    public static func localPendingRecord(
        localId: String,
        activityTypeId: String,
        name: String?,
        value: Int?,
        unit: String?,
        completedAt: String,
        businessDate: BusinessDate,
        source: String
    ) -> ShareCardRecordSnapshot {
        ShareCardRecordSnapshot(
            id: localId,
            activityTypeId: activityTypeId,
            name: name,
            value: value,
            unit: unit,
            completedAt: completedAt,
            businessDate: businessDate,
            source: source,
            isBreakthrough: false,
            version: 1,
            confirmation: .offlinePending,
            isDeleted: false
        )
    }

    public static func buildSingle(recordId: String, context: ShareCardBuildContext) -> ShareCardBuildResult {
        let records = deduplicated(context.records)
        guard let record = records.first(where: { $0.id == recordId }) else {
            return .unavailable(.recordMissing)
        }
        if record.isDeleted { return .unavailable(.recordDeleted) }
        switch resolveType(for: record, catalog: context.catalog) {
        case .failure(let reason):
            return .unavailable(reason)
        case .success(let type, let publicName):
            let historical = isHistorical(record.businessDate, today: context.today)
            let confirmedPB = isConfirmedBreakthrough(record: record, type: type, pbOutcome: context.pbOutcome)
            let delta = confirmedPB ? resolvedDelta(record: record, type: type, events: context.breakthroughs) : nil
            let score = score(for: record, type: type, annotation: nil)
            let illustration = illustration(code: type.code, iconKey: type.iconKey, hero: true)
            let kind: ShareCardKind = confirmedPB ? .singlePB : .singleNormal
            let title: String
            if historical {
                title = "当日打卡"
            } else {
                title = confirmedPB ? "我又突破自己啦！" : "今天，我做到了！"
            }
            let encouragement = confirmedPB ? "又一次，超越了自己！" : "每一次坚持，都值得开心！"
            let streak = streakCaption(checkIn: context.checkIn, date: record.businessDate, today: context.today)
            let planFallback = streak == nil
                ? planFallbackCaption(checkIn: context.checkIn, date: record.businessDate, today: context.today)
                : nil
            let model = ShareCardModel(
                kind: kind,
                dateLabel: dateLabel(record.businessDate),
                title: title,
                heroIllustration: illustration,
                primaryName: publicName,
                primaryScore: score,
                streakCaption: streak,
                planFallbackCaption: planFallback,
                encouragement: encouragement,
                brand: brand,
                showsPBBadge: confirmedPB,
                pbDeltaCaption: deltaCaption(delta: delta, unit: resolvedUnit(record: record, type: type)),
                accessibilitySummary: accessibilitySummary(
                    dateLabel: dateLabel(record.businessDate),
                    name: publicName,
                    score: score,
                    breakthrough: confirmedPB,
                    progress: nil
                )
            )
            return .ready(model)
        }
    }

    public static func buildDaily(date: BusinessDate, context: ShareCardBuildContext) -> ShareCardBuildResult {
        if !context.summaryDataComplete {
            return .unavailable(.summaryIncomplete)
        }
        let merged = mergedSummaryItems(date: date, context: context)
        guard !merged.isEmpty else { return .unavailable(.summaryEmpty) }

        let historical = isHistorical(date, today: context.today)
        let layout = ShareCardSummaryLayout.bucket(itemCount: merged.count)
        let visible = Array(merged.prefix(maxSummaryRows))
        let remaining = max(0, merged.count - maxSummaryRows)
        let overflow = remaining > 0 ? "还有 \(remaining) 项已完成" : nil
        let progress = summaryProgress(checkIn: context.checkIn, itemCount: merged.count, historical: historical)
        let allPlansDone = context.checkIn?.serverConfirmed == true
            && (context.checkIn?.plannedCount ?? 0) > 0
            && context.checkIn?.status == CheckInStatus.completed.rawValue
        let encouragement: String
        if historical {
            encouragement = "一点一点，变得更棒！"
        } else if allPlansDone {
            encouragement = "今天也有好好坚持呀！"
        } else {
            encouragement = "今天也有好好坚持呀！"
        }
        let streak = streakCaption(checkIn: context.checkIn, date: date, today: context.today)
        let model = ShareCardModel(
            kind: .dailySummary,
            dateLabel: dateLabel(date),
            title: historical ? "当日打卡" : "今日打卡",
            items: visible,
            overflowCaption: overflow,
            summaryLayout: layout,
            progressCaption: progress.caption,
            progressValue: progress.value,
            streakCaption: streak,
            encouragement: encouragement,
            brand: brand,
            accessibilitySummary: accessibilitySummary(
                dateLabel: dateLabel(date),
                name: visible.map(\.name).joined(separator: "、"),
                score: visible.first?.score ?? ShareCardScore(),
                breakthrough: visible.contains(where: \.isBreakthrough),
                progress: [progress.caption, progress.value].compactMap { $0 }.joined(separator: " ")
            )
        )
        return .ready(model)
    }

    public static func isPublicNameSafe(_ raw: String) -> Bool {
        let name = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return false }
        let lowered = name.lowercased()
        if forbiddenNameTokens.contains(where: { lowered.contains($0.lowercased()) }) {
            return false
        }
        if name.contains("://") { return false }
        return true
    }

    public static func illustration(code: String, iconKey: String, hero: Bool) -> ShareCardIllustration {
        let key = iconKey.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let resolvedCode = code.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if hero {
            if resolvedCode == "piano" || key == "piano" || key == "pianokeys" { return .pianoHero }
            if resolvedCode == "rope" || key == "rope" { return .ropeHero }
        }
        switch key {
        case "piano", "pianokeys": return .piano
        case "dance": return .dance
        case "rope": return .rope
        case "soccer", "juggling": return .juggling
        case "english_daily": return .englishDaily
        case "reading": return .reading
        case "brush": return .brush
        case "book": return .book
        case "music": return .music
        case "pencil": return .pencil
        case "leaf": return .leaf
        case "heart": return .heart
        case "flag": return .flag
        case "paint": return .paint
        case "run": return .run
        case "swim": return .swim
        case "bike": return .bike
        case "star": return .star
        default:
            switch resolvedCode {
            case "piano": return hero ? .pianoHero : .piano
            case "dance": return .dance
            case "rope": return hero ? .ropeHero : .rope
            case "juggling": return .juggling
            case "english_daily": return .englishDaily
            case "reading": return .reading
            default: return .star
            }
        }
    }

    public static func resolvedUnit(record: ShareCardRecordSnapshot, type: ShareCardCatalogType) -> String? {
        if type.metricType == MetricType.completion.rawValue { return nil }
        let candidates = [record.unit, type.unit].compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
        if let match = candidates.first(where: { allowedUnits.contains($0) }) {
            return match
        }
        if type.metricType == MetricType.minutes.rawValue { return "分钟" }
        if type.metricType == MetricType.count.rawValue { return "个" }
        return nil
    }

    public static func score(
        for record: ShareCardRecordSnapshot,
        type: ShareCardCatalogType,
        annotation: String?
    ) -> ShareCardScore {
        if type.metricType == MetricType.completion.rawValue || (record.value == nil && type.metricType != MetricType.count.rawValue && type.metricType != MetricType.minutes.rawValue) {
            return ShareCardScore(completionText: "已完成")
        }
        guard let value = record.value else {
            return ShareCardScore(completionText: "已完成")
        }
        return ShareCardScore(
            valueText: String(value),
            unitText: resolvedUnit(record: record, type: type),
            annotation: annotation
        )
    }

    public static func isConfirmedBreakthrough(
        record: ShareCardRecordSnapshot,
        type: ShareCardCatalogType,
        pbOutcome: String?
    ) -> Bool {
        guard type.pbEnabled else { return false }
        guard type.metricType != MetricType.completion.rawValue else { return false }
        guard record.confirmation == .confirmed else { return false }
        guard record.isBreakthrough else { return false }
        if let pbOutcome, !pbOutcome.isEmpty, pbOutcome != PBOutcome.breakthrough.rawValue {
            return false
        }
        return true
    }

    public static func resolvedDelta(
        record: ShareCardRecordSnapshot,
        type: ShareCardCatalogType,
        events: [ShareCardBreakthroughSnapshot]
    ) -> (delta: Int, unit: String?)? {
        let unit = resolvedUnit(record: record, type: type)
        let matched = events.first { event in
            eventMatches(record: record, type: type, unit: unit, event: event)
        }
        guard let matched else { return nil }
        return (matched.delta, unit)
    }

    public static func breakthroughSnapshot(
        from event: BreakthroughEventDTO,
        recordId: String? = nil,
        activityTypeId: String? = nil,
        unit: String? = nil
    ) -> ShareCardBreakthroughSnapshot? {
        let delta = event.delta > 0 ? event.delta : (event.newValue - event.previousValue)
        guard delta > 0, event.previousValue + delta == event.newValue else { return nil }
        return ShareCardBreakthroughSnapshot(
            recordId: recordId ?? event.recordId,
            activityTypeId: activityTypeId ?? event.activityTypeId,
            unit: unit ?? event.unit,
            previousValue: event.previousValue,
            newValue: event.newValue,
            delta: delta
        )
    }

    /// 把庆祝回包、个人最佳事件和本地缓存对齐到具体突破记录。禁止用当前 bestValue 反推差值。
    public static func resolvedBreakthroughs(
        records: [ShareCardRecordSnapshot],
        catalog: [ShareCardCatalogType],
        celebrationRecordId: String? = nil,
        celebrationEvent: BreakthroughEventDTO? = nil,
        cachedEvents: [ShareCardBreakthroughSnapshot] = []
    ) -> [ShareCardBreakthroughSnapshot] {
        var collected = cachedEvents
        if let celebrationEvent, let snapshot = breakthroughSnapshot(
            from: celebrationEvent,
            recordId: celebrationRecordId,
            activityTypeId: celebrationEvent.activityTypeId,
            unit: celebrationEvent.unit
        ) {
            collected.append(snapshot)
        }

        var resolved: [ShareCardBreakthroughSnapshot] = []
        for record in records where record.isBreakthrough && record.confirmation == .confirmed && !record.isDeleted {
            guard case .success(let type, _) = resolveType(for: record, catalog: catalog) else { continue }
            let unit = resolvedUnit(record: record, type: type)
            if let match = collected.first(where: { eventMatches(record: record, type: type, unit: unit, event: $0) }) {
                resolved.append(
                    ShareCardBreakthroughSnapshot(
                        recordId: record.id,
                        activityTypeId: record.activityTypeId,
                        unit: unit ?? match.unit,
                        previousValue: match.previousValue,
                        newValue: match.newValue,
                        delta: match.delta
                    )
                )
            }
        }
        return resolved
    }

    private static func eventMatches(
        record: ShareCardRecordSnapshot,
        type: ShareCardCatalogType,
        unit: String?,
        event: ShareCardBreakthroughSnapshot
    ) -> Bool {
        if let recordId = event.recordId, !recordId.isEmpty, recordId != record.id { return false }
        if let typeId = event.activityTypeId, !typeId.isEmpty, typeId != record.activityTypeId, typeId != type.id, typeId != type.code {
            return false
        }
        if let eventUnit = event.unit?.trimmingCharacters(in: .whitespacesAndNewlines), !eventUnit.isEmpty, let unit, eventUnit != unit {
            return false
        }
        if let value = record.value, event.newValue != value { return false }
        return event.delta > 0 && event.previousValue + event.delta == event.newValue
    }

    public static func deltaCaption(delta: (delta: Int, unit: String?)?, unit: String?) -> String? {
        guard let delta else { return nil }
        if let unit, !unit.isEmpty {
            return "比上次最佳多 \(delta.delta) \(unit)"
        }
        return "比上次最佳多 \(delta.delta)"
    }

    public static func compactDeltaCaption(delta: Int, unit: String?) -> String {
        if let unit, !unit.isEmpty { return "+\(delta) \(unit)" }
        return "+\(delta)"
    }

    public static func streakCaption(
        checkIn: ShareCardCheckInSnapshot?,
        date: BusinessDate,
        today: BusinessDate
    ) -> String? {
        guard let checkIn, checkIn.serverConfirmed else { return nil }
        guard let days = checkIn.streakDays, days > 0 else { return nil }
        // 历史日期只能使用该日自己的连续天数，调用方不得把“今天”的天数塞进来。
        _ = date
        _ = today
        return "已连续打卡 \(days) 天"
    }

    public static func planFallbackCaption(
        checkIn: ShareCardCheckInSnapshot?,
        date: BusinessDate,
        today: BusinessDate
    ) -> String? {
        guard let checkIn, checkIn.serverConfirmed else { return nil }
        let planned = checkIn.plannedCount ?? 0
        let completed = checkIn.completedCount ?? 0
        guard planned > 0 else { return nil }
        let prefix = isHistorical(date, today: today) ? "当日计划" : "今日计划"
        return "\(prefix) \(completed)/\(planned)"
    }

    public static func summaryProgress(
        checkIn: ShareCardCheckInSnapshot?,
        itemCount: Int,
        historical: Bool
    ) -> (caption: String?, value: String?) {
        if let checkIn, checkIn.serverConfirmed, let planned = checkIn.plannedCount, planned > 0 {
            let completed = checkIn.completedCount ?? 0
            return (historical ? "当日计划" : "今天的小计划", "\(completed)/\(planned)")
        }
        if itemCount > 0 {
            return (historical ? "当日完成了 \(itemCount) 项" : "今天完成了 \(itemCount) 项", nil)
        }
        return (nil, nil)
    }

    public static func deduplicated(_ records: [ShareCardRecordSnapshot]) -> [ShareCardRecordSnapshot] {
        var best: [String: ShareCardRecordSnapshot] = [:]
        for record in records {
            if let existing = best[record.id] {
                if record.version > existing.version {
                    best[record.id] = record
                }
            } else {
                best[record.id] = record
            }
        }
        return Array(best.values)
    }

    public static func mergedSummaryItems(
        date: BusinessDate,
        context: ShareCardBuildContext
    ) -> [ShareCardItem] {
        let records = eligibleRecords(context.records.filter { $0.businessDate == date }, catalog: context.catalog)
        var groups: [String: [ShareCardRecordSnapshot]] = [:]
        for record in records {
            groups[record.activityTypeId, default: []].append(record)
        }

        var items: [(order: Int, time: String, item: ShareCardItem)] = []
        var consumedTypeIds = Set<String>()

        func appendGroup(typeId: String, source: ShareCardPlanSource, order: Int) {
            guard let grouped = groups[typeId], !grouped.isEmpty else { return }
            guard let sample = grouped.first else { return }
            guard case .success(let type, let publicName) = resolveType(for: sample, catalog: context.catalog) else { return }
            consumedTypeIds.insert(typeId)
            let item = mergedItem(records: grouped, type: type, publicName: publicName, events: context.breakthroughs)
            let time = grouped.map(\.completedAt).min() ?? ""
            items.append((order, time, item))
        }

        var order = 0
        for plan in context.planItems where isCompletedPlanItem(plan) {
            guard isPlanItemInScope(plan, catalog: context.catalog) else { continue }
            if let typeId = resolvedPlanTypeId(plan, catalog: context.catalog, records: records),
               groups[typeId] != nil {
                if consumedTypeIds.contains(typeId) { continue }
                appendGroup(typeId: typeId, source: .mandatory, order: order)
                order += 1
            } else if let synthetic = syntheticPlanItem(plan, catalog: context.catalog) {
                items.append((order, "", synthetic))
                order += 1
            }
        }

        let extras = groups.keys.filter { !consumedTypeIds.contains($0) }.sorted()
        let extraOrdered = extras.sorted { lhs, rhs in
            let left = groups[lhs]?.map(\.completedAt).min() ?? ""
            let right = groups[rhs]?.map(\.completedAt).min() ?? ""
            if left != right { return left < right }
            return lhs < rhs
        }
        for typeId in extraOrdered {
            appendGroup(typeId: typeId, source: .extra, order: order)
            order += 1
        }

        return items.sorted { lhs, rhs in
            if lhs.order != rhs.order { return lhs.order < rhs.order }
            return lhs.time < rhs.time
        }.map(\.item)
    }

    public static func privacyLeakProbe(_ model: ShareCardModel) -> [String] {
        var hits: [String] = []
        let blob = [
            model.dateLabel, model.title, model.primaryName ?? "",
            model.encouragement, model.brand, model.pbDeltaCaption ?? "",
            model.progressCaption ?? "", model.progressValue ?? "",
            model.streakCaption ?? "", model.planFallbackCaption ?? "",
            model.overflowCaption ?? "", model.accessibilitySummary
        ].joined(separator: " ")
        + model.items.map { "\($0.name) \($0.score.valueText ?? "") \($0.score.unitText ?? "")" }.joined()
        let forbidden = [
            "http", "www.", "二维码", "学校", "班级", "dadAvatar", "dadNote", "voiceClip",
            "数学", "英文", "跟读", "单词", "错题", "做题", "今日挑战"
        ]
        for token in forbidden where blob.localizedCaseInsensitiveContains(token) {
            hits.append(token)
        }
        if model.brand != brand { hits.append("brand") }
        return hits
    }

    // MARK: - Internals

    private enum TypeResolution {
        case success(ShareCardCatalogType, String)
        case failure(ShareCardUnavailableReason)
    }

    static func catalogEntry(matching raw: String, in catalog: [ShareCardCatalogType]) -> ShareCardCatalogType? {
        let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return nil }
        if let byId = catalog.first(where: { $0.id == value }) {
            return byId
        }
        guard !ActivityTypeIdentity.isSharedCustomCode(value) else { return nil }
        return catalog.first(where: { $0.code == value })
    }

    private static func resolveType(
        for record: ShareCardRecordSnapshot,
        catalog: [ShareCardCatalogType]
    ) -> TypeResolution {
        guard let type = catalogEntry(matching: record.activityTypeId, in: catalog) else {
            if let name = record.name, isLearningName(name) {
                return .failure(.typeOutOfScope)
            }
            return .failure(.typeOutOfScope)
        }
        if isLearningType(type) { return .failure(.typeOutOfScope) }
        if !type.isActive { return .failure(.typeInactive) }
        if type.isPreset && !allowedPresetCodes.contains(type.code) { return .failure(.typeOutOfScope) }
        if type.metricType == MetricType.learning.rawValue { return .failure(.typeOutOfScope) }
        let publicName = publicName(record: record, type: type)
        guard isPublicNameSafe(publicName) else { return .failure(.unsafeName) }
        return .success(type, publicName)
    }

    private static func publicName(record: ShareCardRecordSnapshot, type: ShareCardCatalogType) -> String {
        if type.isPreset {
            switch type.code {
            case "piano": return "钢琴"
            case "dance": return "舞蹈"
            case "rope": return "跳绳"
            case "juggling": return "颠球"
            case "english_daily": return "英语"
            case "reading": return "阅读"
            default: break
            }
        }
        let saved = type.name.trimmingCharacters(in: .whitespacesAndNewlines)
        if !saved.isEmpty { return saved }
        return record.name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    }

    private static func isLearningType(_ type: ShareCardCatalogType) -> Bool {
        if ActivityVisibilityPolicy.learningCodes.contains(type.code) { return true }
        if type.category == ActivityCategory.learning.rawValue { return true }
        if type.metricType == MetricType.learning.rawValue { return true }
        if isLearningName(type.name) { return true }
        return false
    }

    private static func isLearningName(_ name: String) -> Bool {
        ["数学", "英文"].contains(name)
    }

    private static func isCompletedPlanItem(_ item: ShareCardPlanItemSnapshot) -> Bool {
        PlanItemListPolicy.normalizedStatus(item.status) == PlanItemStatus.completed.rawValue
    }

    private static func isPlanItemInScope(_ item: ShareCardPlanItemSnapshot, catalog: [ShareCardCatalogType]) -> Bool {
        if ActivityVisibilityPolicy.isLearningPlanItem(code: item.code, name: item.name) { return false }
        if let typeId = item.activityTypeId, let type = catalogEntry(matching: typeId, in: catalog) {
            return !isLearningType(type) && type.isActive
        }
        return isPublicNameSafe(item.name)
    }

    private static func eligibleRecords(
        _ records: [ShareCardRecordSnapshot],
        catalog: [ShareCardCatalogType]
    ) -> [ShareCardRecordSnapshot] {
        deduplicated(records).filter { record in
            guard !record.isDeleted else { return false }
            if case .success = resolveType(for: record, catalog: catalog) { return true }
            return false
        }
    }

    private static func resolvedPlanTypeId(
        _ plan: ShareCardPlanItemSnapshot,
        catalog: [ShareCardCatalogType],
        records: [ShareCardRecordSnapshot]
    ) -> String? {
        if let typeId = plan.activityTypeId, records.contains(where: { $0.activityTypeId == typeId }) {
            return typeId
        }
        if let typeId = plan.activityTypeId, let type = catalogEntry(matching: typeId, in: catalog) {
            if records.contains(where: { $0.activityTypeId == type.id || (!type.id.isEmpty && $0.activityTypeId == type.id) }) {
                return records.first(where: { $0.activityTypeId == type.id })?.activityTypeId ?? type.id
            }
            return type.id.isEmpty ? type.code : type.id
        }
        if !ActivityTypeIdentity.isSharedCustomCode(plan.code),
           let type = catalog.first(where: { $0.code == plan.code }) {
            if records.contains(where: { $0.activityTypeId == type.id || $0.activityTypeId == type.code }) {
                return records.first(where: { $0.activityTypeId == type.id || $0.activityTypeId == type.code })?.activityTypeId
            }
            return type.id.isEmpty ? type.code : type.id
        }
        if let type = catalog.first(where: { $0.name == plan.name }) {
            if records.contains(where: { $0.activityTypeId == type.id || $0.activityTypeId == type.code }) {
                return records.first(where: { $0.activityTypeId == type.id || $0.activityTypeId == type.code })?.activityTypeId
            }
            return type.id.isEmpty ? type.code : type.id
        }
        return nil
    }

    private static func syntheticPlanItem(
        _ plan: ShareCardPlanItemSnapshot,
        catalog: [ShareCardCatalogType]
    ) -> ShareCardItem? {
        let type = catalogEntry(matching: plan.activityTypeId ?? "", in: catalog)
            ?? (!ActivityTypeIdentity.isSharedCustomCode(plan.code) ? catalog.first(where: { $0.code == plan.code }) : nil)
            ?? catalog.first(where: { $0.name == plan.name })
        let name = type.flatMap { presetName($0) } ?? plan.name
        guard isPublicNameSafe(name) else { return nil }
        let illustration = illustration(code: type?.code ?? plan.code, iconKey: type?.iconKey ?? "", hero: false)
        return ShareCardItem(
            name: name,
            illustration: illustration,
            score: ShareCardScore(completionText: "已完成"),
            isBreakthrough: false
        )
    }

    private static func presetName(_ type: ShareCardCatalogType) -> String? {
        guard type.isPreset else { return nil }
        switch type.code {
        case "piano": return "钢琴"
        case "dance": return "舞蹈"
        case "rope": return "跳绳"
        case "juggling": return "颠球"
        case "english_daily": return "英语"
        case "reading": return "阅读"
        default: return nil
        }
    }

    private static func mergedItem(
        records: [ShareCardRecordSnapshot],
        type: ShareCardCatalogType,
        publicName: String,
        events: [ShareCardBreakthroughSnapshot]
    ) -> ShareCardItem {
        let confirmed = records.filter { $0.confirmation == .confirmed }
        let pool = confirmed.isEmpty ? records : confirmed
        let illustration = illustration(code: type.code, iconKey: type.iconKey, hero: false)
        let breakthrough = pool.contains { isConfirmedBreakthrough(record: $0, type: type, pbOutcome: nil) }

        if type.metricType == MetricType.completion.rawValue {
            return ShareCardItem(
                name: publicName,
                illustration: illustration,
                score: ShareCardScore(completionText: "已完成"),
                isBreakthrough: false
            )
        }

        if type.metricType == MetricType.minutes.rawValue {
            let total = pool.compactMap(\.value).reduce(0, +)
            let annotation = pool.count > 1 ? "共" : nil
            return ShareCardItem(
                name: publicName,
                illustration: illustration,
                score: ShareCardScore(valueText: String(total), unitText: "分钟", annotation: annotation),
                isBreakthrough: breakthrough
            )
        }

        let best = pool.max { lhs, rhs in
            (lhs.value ?? 0) < (rhs.value ?? 0)
        }
        let annotation = pool.count > 1 ? "最高单次" : nil
        let unit = best.flatMap { resolvedUnit(record: $0, type: type) } ?? "个"
        return ShareCardItem(
            name: publicName,
            illustration: illustration,
            score: ShareCardScore(
                valueText: best?.value.map(String.init),
                unitText: unit,
                annotation: annotation
            ),
            isBreakthrough: breakthrough
        )
    }

    private static func accessibilitySummary(
        dateLabel: String,
        name: String,
        score: ShareCardScore,
        breakthrough: Bool,
        progress: String?
    ) -> String {
        var parts = [dateLabel, name]
        if let completion = score.completionText {
            parts.append(completion)
        } else if let value = score.valueText {
            parts.append([score.annotation, value, score.unitText].compactMap { $0 }.joined(separator: " "))
        }
        if breakthrough { parts.append("新纪录") }
        if let progress, !progress.isEmpty { parts.append(progress) }
        return parts.joined(separator: "，")
    }
}
