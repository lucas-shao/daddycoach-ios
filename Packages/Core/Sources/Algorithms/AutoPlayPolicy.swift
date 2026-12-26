import Domain
import Foundation
import Wire

public enum AutoPlayKind: String, Equatable, Sendable, Codable {
    case dailyGreeting
    case checkin
    case personalBest
}

/// 当天已自动播放记录。跨日由 `normalized` 清空。
public struct AutoPlayDayState: Equatable, Sendable, Codable {
    public var businessDate: String
    public var playedEventIds: [String]
    public var ordinaryAutoPlayCount: Int
    public var greetingCount: Int
    public var checkinCount: Int

    public init(
        businessDate: String,
        playedEventIds: [String] = [],
        ordinaryAutoPlayCount: Int = 0,
        greetingCount: Int = 0,
        checkinCount: Int = 0
    ) {
        self.businessDate = businessDate
        self.playedEventIds = playedEventIds
        self.ordinaryAutoPlayCount = ordinaryAutoPlayCount
        self.greetingCount = greetingCount
        self.checkinCount = checkinCount
    }

    public static func empty(date: String) -> AutoPlayDayState {
        AutoPlayDayState(businessDate: date)
    }

    public func hasPlayed(_ eventId: String) -> Bool {
        playedEventIds.contains(eventId)
    }
}

public struct AutoPlayEnvironment: Equatable, Sendable {
    public var isMuted: Bool
    public var isRecording: Bool
    public var isEnglishLeadPlaying: Bool
    public var isAudioInterrupted: Bool
    public var isAudioChannelBusy: Bool

    public init(
        isMuted: Bool = false,
        isRecording: Bool = false,
        isEnglishLeadPlaying: Bool = false,
        isAudioInterrupted: Bool = false,
        isAudioChannelBusy: Bool = false
    ) {
        self.isMuted = isMuted
        self.isRecording = isRecording
        self.isEnglishLeadPlaying = isEnglishLeadPlaying
        self.isAudioInterrupted = isAudioInterrupted
        self.isAudioChannelBusy = isAudioChannelBusy
    }

    public var blocksAutoPlay: Bool {
        isMuted || isRecording || isEnglishLeadPlaying || isAudioInterrupted || isAudioChannelBusy
    }
}

/// 普通自动语音上限、问候触发与同一事件去重。纯逻辑，不访问网络或磁盘。
public enum AutoPlayPolicy {
    public static let ordinaryDailyLimit = 3
    public static let greetingDailyLimit = 1
    public static let checkinDailyLimit = 1

    public static func greetingEventId(businessDate: String) -> String {
        "daily_greeting:\(businessDate)"
    }

    public static func checkinEventId(businessDate: String) -> String {
        "checkin:\(businessDate)"
    }

    public static func personalBestEventId(_ eventId: String) -> String {
        "pb:\(eventId)"
    }

    /// 首页或日历上能展示的留言视为有效留言：有文字或有语音。
    public static func hasValidDadNote(_ note: DadNoteDTO?) -> Bool {
        guard let note else { return false }
        let text = note.content?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return !text.isEmpty || note.hasAudio
    }

    public static func normalized(_ state: AutoPlayDayState?, today: String) -> AutoPlayDayState {
        guard let state, state.businessDate == today else {
            return .empty(date: today)
        }
        return state
    }

    public static func shouldAutoPlayDailyGreeting(
        businessDate: String,
        dadNote: DadNoteDTO?,
        state: AutoPlayDayState,
        environment: AutoPlayEnvironment
    ) -> Bool {
        let today = normalized(state, today: businessDate)
        if environment.blocksAutoPlay { return false }
        if hasValidDadNote(dadNote) { return false }
        if today.greetingCount >= greetingDailyLimit { return false }
        if today.ordinaryAutoPlayCount >= ordinaryDailyLimit { return false }
        if today.hasPlayed(greetingEventId(businessDate: businessDate)) { return false }
        return true
    }

    public static func shouldAutoPlayCheckin(
        businessDate: String,
        state: AutoPlayDayState,
        environment: AutoPlayEnvironment
    ) -> Bool {
        let today = normalized(state, today: businessDate)
        if environment.blocksAutoPlay { return false }
        if today.checkinCount >= checkinDailyLimit { return false }
        if today.ordinaryAutoPlayCount >= ordinaryDailyLimit { return false }
        if today.hasPlayed(checkinEventId(businessDate: businessDate)) { return false }
        return true
    }

    /// PB 庆祝可独立播放，不计入普通 3 次上限，但仍尊重静音、互斥和同一事件去重。
    public static func shouldAutoPlayPersonalBest(
        eventId: String,
        businessDate: String,
        state: AutoPlayDayState,
        environment: AutoPlayEnvironment
    ) -> Bool {
        let today = normalized(state, today: businessDate)
        if environment.blocksAutoPlay { return false }
        if today.hasPlayed(personalBestEventId(eventId)) { return false }
        return true
    }

    /// 爸爸留言只由女儿主动点播，不计入自动播放次数。
    public static func countsTowardAutoPlayLimit(_ kind: AutoPlayKind) -> Bool {
        switch kind {
        case .dailyGreeting, .checkin:
            return true
        case .personalBest:
            return false
        }
    }

    public static func recordingAutoPlay(
        _ state: AutoPlayDayState,
        kind: AutoPlayKind,
        eventId: String,
        businessDate: String
    ) -> AutoPlayDayState {
        var next = normalized(state, today: businessDate)
        if next.hasPlayed(eventId) { return next }
        next.playedEventIds.append(eventId)
        switch kind {
        case .dailyGreeting:
            next.greetingCount += 1
            next.ordinaryAutoPlayCount += 1
        case .checkin:
            next.checkinCount += 1
            next.ordinaryAutoPlayCount += 1
        case .personalBest:
            break
        }
        return next
    }
}
