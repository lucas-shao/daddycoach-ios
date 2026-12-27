import Foundation
import Wire

/// 活动项目 ID 必须是服务端 ULID。预设 code 只能用于展示和本地查找，不能写入提交。
public enum ActivityTypeIdentity {
    public static let presetCodes: Set<String> = [
        "piano", "dance", "rope", "juggling", "math", "english", "english_daily", "reading"
    ]
    /// 所有自定义项目共用这个 code，不能拿来当列表身份或唯一查找键。
    public static let sharedCustomCode = "custom"
    public static let missingServerIdMessage = "项目信息还没准备好，请稍后再记"
    private static let crockford = CharacterSet(charactersIn: "0123456789ABCDEFGHJKMNPQRSTVWXYZ")

    public static func isSharedCustomCode(_ raw: String) -> Bool {
        normalized(raw).lowercased() == sharedCustomCode
    }

    /// 列表 / ForEach 身份：优先唯一 id；id 缺失时，只有非 custom 的预设 code 才能回退。
    public static func listIdentity(for type: ActivityTypeDTO) -> String {
        listIdentity(id: type.id, code: type.code, name: type.name)
    }

    public static func listIdentity(id: String, code: String, name: String) -> String {
        let resolvedId = normalized(id)
        if !resolvedId.isEmpty { return resolvedId }
        let resolvedCode = normalized(code)
        if !resolvedCode.isEmpty && !isSharedCustomCode(resolvedCode) {
            return resolvedCode
        }
        let resolvedName = normalized(name)
        if !resolvedName.isEmpty { return "custom:\(resolvedName)" }
        return resolvedCode.isEmpty ? "custom" : resolvedCode
    }

    public static func normalized(_ raw: String) -> String {
        raw.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    public static func isPresetCode(_ raw: String) -> Bool {
        presetCodes.contains(normalized(raw).lowercased())
    }

    /// Crockford Base32、26 位的 ULID。预设 code 一律不算真实 ID。
    public static func isServerAssignedId(_ raw: String) -> Bool {
        let value = normalized(raw).uppercased()
        guard value.count == 26 else { return false }
        guard !isPresetCode(value) else { return false }
        return value.unicodeScalars.allSatisfy { crockford.contains($0) }
    }

    public static func catalogEntry(
        matching raw: String,
        in catalog: [ActivityTypeDTO]
    ) -> ActivityTypeDTO? {
        let value = normalized(raw)
        guard !value.isEmpty else { return nil }
        if let byId = catalog.first(where: { $0.id == value }) {
            return byId
        }
        // `custom` 会被多个自定义项目共用，不能按 code 取第一条。
        guard !isSharedCustomCode(value) else { return nil }
        return catalog.first(where: { $0.code == value })
    }

    /// 把路由或回退目录里的 code / 旧 ID 解析成可提交的 ULID。拿不到真实 ID 时返回 nil。
    public static func resolvedServerId(
        raw: String,
        catalog: [ActivityTypeDTO]
    ) -> String? {
        let value = normalized(raw)
        if isServerAssignedId(value) { return value }
        guard let match = catalogEntry(matching: value, in: catalog) else { return nil }
        return isServerAssignedId(match.id) ? match.id : nil
    }

    public static func canSubmit(raw: String, catalog: [ActivityTypeDTO]) -> Bool {
        resolvedServerId(raw: raw, catalog: catalog) != nil
    }

    /// 离线回退目录：优先沿用上次缓存里的真实 ULID；没有缓存时只保留 code，id 留空，避免把 code 当 ID。
    public static func fallbackPresets(cachedCatalog: [ActivityTypeDTO]) -> [ActivityTypeDTO] {
        let cachedPresets = cachedCatalog.filter { isServerAssignedId($0.id) && ($0.isPreset || isPresetCode($0.code)) }
        if !cachedPresets.isEmpty {
            var merged = cachedCatalog.filter { isServerAssignedId($0.id) }
            for preset in displayOnlyPresets() where !merged.contains(where: { $0.code == preset.code }) {
                let nameTaken = merged.contains {
                    $0.isActive && $0.name.compare(preset.name, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame
                }
                if nameTaken { continue }
                merged.append(preset)
            }
            return merged
        }
        return displayOnlyPresets()
    }

    public static func navigationId(for type: ActivityTypeDTO) -> String {
        if isServerAssignedId(type.id) { return type.id }
        let resolvedId = normalized(type.id)
        if !resolvedId.isEmpty { return resolvedId }
        if !isSharedCustomCode(type.code) { return type.code }
        return listIdentity(for: type)
    }

    /// 刷新目录时保留上次已知、但这次服务端没返回的项目元数据，供历史记录 / 首页 / 个人最佳回退。
    /// 真实后端 `GET /activity-types` 只返回启用项，因此缺失条目必须强制 `isActive = false`，不能按旧缓存复活。
    public static func retainingKnownMetadata(
        fetched: [ActivityTypeDTO],
        previous: [ActivityTypeDTO]
    ) -> [ActivityTypeDTO] {
        var merged = fetched
        var seen = Set(fetched.map { listIdentity(for: $0) })
        for type in previous {
            let key = listIdentity(for: type)
            if seen.insert(key).inserted {
                merged.append(inactiveRetainedCopy(type))
            }
        }
        return merged
    }

    /// 本地缓存里还在、但最新服务端目录已省略的条目：保留展示元数据，一律视为停用。
    public static func inactiveRetainedCopy(_ type: ActivityTypeDTO) -> ActivityTypeDTO {
        var retained = type
        retained.isActive = false
        return retained
    }

    public static func displayOnlyPresets() -> [ActivityTypeDTO] {
        [
            ActivityTypeDTO(id: "", code: "piano", name: "钢琴", category: "interest", iconKey: "piano", metricType: "minutes", unit: "分钟", pbEnabled: true, softLimit: 120, hardLimit: 1440, isPreset: true, isActive: true, version: 1),
            ActivityTypeDTO(id: "", code: "dance", name: "舞蹈", category: "interest", iconKey: "dance", metricType: "minutes", unit: "分钟", pbEnabled: true, softLimit: 120, hardLimit: 1440, isPreset: true, isActive: true, version: 1),
            ActivityTypeDTO(id: "", code: "rope", name: "跳绳", category: "sport", iconKey: "rope", metricType: "count", unit: "个", pbEnabled: true, softLimit: 1000, hardLimit: 99999, isPreset: true, isActive: true, version: 1),
            ActivityTypeDTO(id: "", code: "juggling", name: "颠球", category: "sport", iconKey: "soccer", metricType: "count", unit: "个", pbEnabled: true, softLimit: 500, hardLimit: 99999, isPreset: true, isActive: true, version: 1),
            ActivityTypeDTO(id: "", code: "english_daily", name: "英语", category: "interest", iconKey: "english_daily", metricType: "minutes", unit: "分钟", pbEnabled: true, softLimit: 120, hardLimit: 1440, isPreset: true, isActive: true, version: 1),
            ActivityTypeDTO(id: "", code: "reading", name: "阅读", category: "interest", iconKey: "reading", metricType: "minutes", unit: "分钟", pbEnabled: true, softLimit: 120, hardLimit: 1440, isPreset: true, isActive: true, version: 1)
        ]
    }
}

public enum ActivityRecordSubmitPolicy {
    /// 一次提交只入队一次。失败后不得再补一条 offline 副本。
    public static let allowsDuplicateOfflineCopyAfterFailure = false

    public static func resolvedRequest(
        activityTypeId: String,
        value: Int?,
        completedAt: String,
        offline: Bool,
        outlierConfirmToken: String?,
        planItemId: String?,
        catalog: [ActivityTypeDTO]
    ) -> CreateActivityRecordRequest? {
        guard let serverId = ActivityTypeIdentity.resolvedServerId(raw: activityTypeId, catalog: catalog) else {
            return nil
        }
        return CreateActivityRecordRequest(
            activityTypeId: serverId,
            value: value,
            completedAt: completedAt,
            offline: offline,
            outlierConfirmToken: outlierConfirmToken,
            planItemId: planItemId
        )
    }
}
