import Domain
import Foundation
import Wire

/// 展示用单位 / 度量类型：优先记录或接口自己的字段，再按单位推断，最后才用目录元数据。
public enum ActivityMetricDisplayPolicy {
    public static let durationUnits: Set<String> = [
        "分钟", "小时", "秒",
        "min", "mins", "minute", "minutes",
        "hour", "hours", "hr", "hrs",
        "sec", "secs", "second", "seconds"
    ]
    public static let countUnits: Set<String> = [
        "个", "次", "下", "count", "counts"
    ]

    public static func trimmed(_ raw: String?) -> String? {
        guard let raw else { return nil }
        let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? nil : value
    }

    public static func inferredMetricType(unit: String?) -> String? {
        guard let unit = trimmed(unit) else { return nil }
        let folded = unit.lowercased()
        if durationUnits.contains(unit) || durationUnits.contains(folded) {
            return MetricType.minutes.rawValue
        }
        if countUnits.contains(unit) || countUnits.contains(folded) {
            return MetricType.count.rawValue
        }
        return nil
    }

    public static func resolvedMetricType(
        payload: String?,
        unit: String?,
        catalog: String?
    ) -> String? {
        if let payload = trimmed(payload) { return payload }
        if let inferred = inferredMetricType(unit: unit) { return inferred }
        return trimmed(catalog)
    }

    public static func resolvedUnit(
        payload: String?,
        catalog: String?,
        metricType: String?
    ) -> String? {
        if let payload = trimmed(payload) { return payload }
        if let catalog = trimmed(catalog) { return catalog }
        let label = ActivityRecordPolicy.unitLabel(metricType: metricType ?? "", unit: nil)
        return label.isEmpty ? nil : label
    }

    public static func resolvedDisplay(
        payloadUnit: String?,
        payloadMetricType: String?,
        catalogUnit: String?,
        catalogMetricType: String?
    ) -> (unit: String?, metricType: String?) {
        let unit = resolvedUnit(
            payload: payloadUnit,
            catalog: catalogUnit,
            metricType: resolvedMetricType(
                payload: payloadMetricType,
                unit: payloadUnit ?? catalogUnit,
                catalog: catalogMetricType
            )
        )
        let metricType = resolvedMetricType(
            payload: payloadMetricType,
            unit: unit,
            catalog: catalogMetricType
        )
        return (unit, metricType)
    }
}
