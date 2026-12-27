import Domain
import Foundation
import Wire

public enum ActivityTypePolicy {
    public static let nameMinLength = 1
    public static let nameMaxLength = 12
    public static let maxActiveCustomTypes = 12
    public static let reservedNames: Set<String> = ["数学", "英文"]

    public struct IconOption: Sendable, Hashable {
        public var key: String
        public var label: String
        public init(key: String, label: String) {
            self.key = key
            self.label = label
        }
    }

    public static let iconCatalog: [IconOption] = [
        IconOption(key: "brush", label: "毛笔"),
        IconOption(key: "book", label: "书本"),
        IconOption(key: "star", label: "星星"),
        IconOption(key: "music", label: "音符"),
        IconOption(key: "pencil", label: "铅笔"),
        IconOption(key: "leaf", label: "叶子"),
        IconOption(key: "heart", label: "爱心"),
        IconOption(key: "flag", label: "小旗"),
        IconOption(key: "paint", label: "画笔"),
        IconOption(key: "run", label: "跑步"),
        IconOption(key: "swim", label: "游泳"),
        IconOption(key: "bike", label: "骑车")
    ]

    public static func trimmedName(_ raw: String) -> String {
        raw.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    public static func nameLength(_ raw: String) -> Int {
        trimmedName(raw).count
    }

    public static func validateName(_ raw: String, existing: [ActivityTypeDTO], excludingId: String? = nil) -> String? {
        let name = trimmedName(raw)
        if name.isEmpty { return "先给这个项目起个名字吧" }
        if name.count < nameMinLength || name.count > nameMaxLength {
            return "项目名称需要 1 到 12 个字"
        }
        if reservedNames.contains(name) {
            return "数学和英文有专门的学习流程，不能再用这个名字"
        }
        let duplicated = existing.contains { type in
            type.id != excludingId && trimmedName(type.name) == name
        }
        if duplicated {
            return "已经有同名项目了，可以直接用原来的"
        }
        return nil
    }

    public static func unit(for metricType: String, preferred: String?) -> String? {
        switch metricType {
        case MetricType.minutes.rawValue:
            return "分钟"
        case MetricType.count.rawValue:
            if preferred == "次" { return "次" }
            return "个"
        case MetricType.completion.rawValue:
            return nil
        default:
            return preferred
        }
    }

    public static func metricLabel(_ metricType: String) -> String {
        switch metricType {
        case MetricType.count.rawValue: return "次数"
        case MetricType.minutes.rawValue: return "分钟"
        case MetricType.completion.rawValue: return "仅完成"
        case MetricType.learning.rawValue: return "学习"
        default: return metricType
        }
    }

    public static func unitCaption(metricType: String, unit: String?) -> String {
        if metricType == MetricType.completion.rawValue { return "仅完成" }
        if metricType == MetricType.minutes.rawValue { return "按分钟记录" }
        let resolved = unit?.isEmpty == false ? unit! : (self.unit(for: metricType, preferred: unit) ?? "")
        if metricType == MetricType.count.rawValue {
            if resolved.isEmpty || resolved == "个" { return "按次数（个）记录" }
            return "按\(resolved)记录"
        }
        if resolved.isEmpty { return metricLabel(metricType) }
        return "按\(resolved)记录"
    }

    public static func pbEnabled(for metricType: String) -> Bool {
        metricType == MetricType.count.rawValue || metricType == MetricType.minutes.rawValue
    }

    public static func activeCustomCount(_ types: [ActivityTypeDTO]) -> Int {
        types.filter { !$0.isPreset && $0.isActive }.count
    }

    public static func canCreateCustom(_ types: [ActivityTypeDTO]) -> Bool {
        activeCustomCount(types) < maxActiveCustomTypes
    }

    public static func createLimitMessage() -> String {
        "启用的自定义项目最多 12 个，可以先停用一个再添加"
    }

    /// 已有历史记录后，度量单位不可随意变更。没有历史记录时，所有项目都可以改记录方式或单位。
    public static func canChangeUnit(isPreset: Bool, hasRecords: Bool) -> Bool {
        _ = isPreset
        return !hasRecords
    }

    public static func unitProtectionMessage(hasRecords: Bool) -> String {
        if hasRecords {
            return "这个项目已经有历史记录，不能改记录方式或单位。需要的话可以删除后新建一个项目。"
        }
        return "没有历史记录时可以改记录方式和单位。"
    }

    public static let deleteConfirmMessage = "删除后将从我的项目、周计划和记一下中隐藏，但不会影响历史打卡记录和个人最佳"

    public static func deactivateConfirmMessage(name: String) -> String {
        "删除「\(name)」后，\(deleteConfirmMessage)"
    }

    public static func sortedCatalog(_ types: [ActivityTypeDTO]) -> [ActivityTypeDTO] {
        types.sorted { lhs, rhs in
            if lhs.sortOrder != rhs.sortOrder { return lhs.sortOrder < rhs.sortOrder }
            if lhs.isActive != rhs.isActive { return lhs.isActive && !rhs.isActive }
            return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
        }
    }

    public static func recordableTypes(_ types: [ActivityTypeDTO]) -> [ActivityTypeDTO] {
        sortedCatalog(ActivityVisibilityPolicy.selectablePlanTypes(types))
    }

    public static func historyFilterTypes(_ types: [ActivityTypeDTO]) -> [ActivityTypeDTO] {
        sortedCatalog(ActivityVisibilityPolicy.visibleTypes(types))
    }

    public static func catalogForManagement(
        _ types: [ActivityTypeDTO],
        learningEnabled: Bool = FeatureFlags.learningEnabled
    ) -> [ActivityTypeDTO] {
        sortedCatalog(
            ActivityVisibilityPolicy.visibleTypes(types, learningEnabled: learningEnabled).filter(\.isActive)
        )
    }
}
