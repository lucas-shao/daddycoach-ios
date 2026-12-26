import Domain
import Foundation
import Wire

/// 纯文字「爸爸留的话」：可见性、日期与保存时间格式。
public enum DadNoteTextPolicy {
    public static let title = "爸爸留的话"
    public static let homeAction = "查看当天打卡 ›"
    public static let growthTimeFallback = ""

    public static func trimmedContent(_ note: DadNoteDTO?) -> String? {
        guard let note else { return nil }
        let text = note.content?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return text.isEmpty ? nil : text
    }

    public static func isRevoked(_ note: DadNoteDTO?) -> Bool {
        guard let raw = note?.revokedAt?.trimmingCharacters(in: .whitespacesAndNewlines) else { return false }
        return !raw.isEmpty
    }

    /// 未撤销且文字去空白后非空。只有语音、空白或缺失都不算文字留言。
    public static func isVisibleTextNote(_ note: DadNoteDTO?) -> Bool {
        guard let note, !isRevoked(note) else { return false }
        return trimmedContent(note) != nil
    }

    public static func showsOnHome(_ note: DadNoteDTO?, today: BusinessDate) -> Bool {
        guard isVisibleTextNote(note), let note else { return false }
        return note.targetDate <= today
    }

    public static func showsOnGrowthDetail(_ note: DadNoteDTO?) -> Bool {
        isVisibleTextNote(note)
    }

    public static func homeDatePill(_ date: BusinessDate) -> String {
        "\(date.month) 月 \(date.day) 日"
    }

    /// UTC+8（Asia/Shanghai）显示为「M月D日 HH:mm」，例如「12月26日 22:40」。
    public static func savedAtCaption(_ iso: String?) -> String? {
        guard let iso, !iso.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        guard let date = parseISO8601(iso) else { return nil }
        let comps = BusinessCalendar.calendar.dateComponents([.month, .day, .hour, .minute], from: date)
        guard let month = comps.month, let day = comps.day, let hour = comps.hour, let minute = comps.minute else {
            return nil
        }
        return String(format: "%d月%d日 %02d:%02d", month, day, hour, minute)
    }

    public static func parseISO8601(_ raw: String) -> Date? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let withFraction = ISO8601DateFormatter()
        withFraction.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = withFraction.date(from: trimmed) { return date }
        let plain = ISO8601DateFormatter()
        plain.formatOptions = [.withInternetDateTime]
        if let date = plain.date(from: trimmed) { return date }
        let fallback = DateFormatter()
        fallback.locale = Locale(identifier: "en_US_POSIX")
        fallback.timeZone = BusinessCalendar.timeZone
        fallback.dateFormat = "yyyy-MM-dd'T'HH:mm:ssXXXXX"
        return fallback.date(from: trimmed)
    }
}
