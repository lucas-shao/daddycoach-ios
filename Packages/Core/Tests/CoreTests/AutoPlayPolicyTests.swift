import Algorithms
import Domain
import Wire
import XCTest

final class AutoPlayPolicyTests: XCTestCase {
    private let today = "2026-12-26"
    private let idle = AutoPlayEnvironment()

    func testGreetingPlaysOnFirstEntryWhenNoNote() {
        XCTAssertTrue(
            AutoPlayPolicy.shouldAutoPlayDailyGreeting(
                businessDate: today,
                dadNote: nil,
                state: .empty(date: today),
                environment: idle
            )
        )
    }

    func testGreetingSkippedWhenValidNoteExists() {
        XCTAssertFalse(
            AutoPlayPolicy.shouldAutoPlayDailyGreeting(
                businessDate: today,
                dadNote: note(content: "不错不错，继续加油", hasAudio: true),
                state: .empty(date: today),
                environment: idle
            )
        )
        XCTAssertTrue(AutoPlayPolicy.hasValidDadNote(note(content: "只有文字", hasAudio: false)))
        XCTAssertTrue(AutoPlayPolicy.hasValidDadNote(note(content: nil, hasAudio: true)))
        XCTAssertFalse(AutoPlayPolicy.hasValidDadNote(note(content: "  ", hasAudio: false)))
        XCTAssertFalse(AutoPlayPolicy.hasValidDadNote(nil))
    }

    func testGreetingSkippedWhenMutedRecordingEnglishLeadOrInterrupted() {
        let state = AutoPlayDayState.empty(date: today)
        XCTAssertFalse(
            AutoPlayPolicy.shouldAutoPlayDailyGreeting(
                businessDate: today,
                dadNote: nil,
                state: state,
                environment: AutoPlayEnvironment(isMuted: true)
            )
        )
        XCTAssertFalse(
            AutoPlayPolicy.shouldAutoPlayDailyGreeting(
                businessDate: today,
                dadNote: nil,
                state: state,
                environment: AutoPlayEnvironment(isRecording: true)
            )
        )
        XCTAssertFalse(
            AutoPlayPolicy.shouldAutoPlayDailyGreeting(
                businessDate: today,
                dadNote: nil,
                state: state,
                environment: AutoPlayEnvironment(isEnglishLeadPlaying: true)
            )
        )
        XCTAssertFalse(
            AutoPlayPolicy.shouldAutoPlayDailyGreeting(
                businessDate: today,
                dadNote: nil,
                state: state,
                environment: AutoPlayEnvironment(isAudioInterrupted: true)
            )
        )
        XCTAssertFalse(
            AutoPlayPolicy.shouldAutoPlayDailyGreeting(
                businessDate: today,
                dadNote: nil,
                state: state,
                environment: AutoPlayEnvironment(isAudioChannelBusy: true)
            )
        )
    }

    func testGreetingDoesNotReplayAfterPersistedRecordOrRestart() {
        let eventId = AutoPlayPolicy.greetingEventId(businessDate: today)
        let played = AutoPlayPolicy.recordingAutoPlay(
            .empty(date: today),
            kind: .dailyGreeting,
            eventId: eventId,
            businessDate: today
        )
        XCTAssertEqual(played.greetingCount, 1)
        XCTAssertEqual(played.ordinaryAutoPlayCount, 1)
        XCTAssertTrue(played.hasPlayed(eventId))
        XCTAssertFalse(
            AutoPlayPolicy.shouldAutoPlayDailyGreeting(
                businessDate: today,
                dadNote: nil,
                state: played,
                environment: idle
            )
        )

        let encoded = try! JSONEncoder().encode(played)
        let restored = try! JSONDecoder().decode(AutoPlayDayState.self, from: encoded)
        XCTAssertFalse(
            AutoPlayPolicy.shouldAutoPlayDailyGreeting(
                businessDate: today,
                dadNote: nil,
                state: restored,
                environment: idle
            )
        )
    }

    func testSameGreetingEventIsDedupedAndDoesNotDoubleCount() {
        let eventId = AutoPlayPolicy.greetingEventId(businessDate: today)
        let once = AutoPlayPolicy.recordingAutoPlay(
            .empty(date: today),
            kind: .dailyGreeting,
            eventId: eventId,
            businessDate: today
        )
        let twice = AutoPlayPolicy.recordingAutoPlay(
            once,
            kind: .dailyGreeting,
            eventId: eventId,
            businessDate: today
        )
        XCTAssertEqual(twice, once)
        XCTAssertEqual(twice.ordinaryAutoPlayCount, 1)
    }

    func testDailyCapsGreetingOnceCheckinOnceOrdinaryThree() {
        var state = AutoPlayDayState.empty(date: today)
        XCTAssertTrue(AutoPlayPolicy.shouldAutoPlayCheckin(businessDate: today, state: state, environment: idle))
        state = AutoPlayPolicy.recordingAutoPlay(
            state,
            kind: .checkin,
            eventId: AutoPlayPolicy.checkinEventId(businessDate: today),
            businessDate: today
        )
        XCTAssertFalse(AutoPlayPolicy.shouldAutoPlayCheckin(businessDate: today, state: state, environment: idle))

        state = AutoPlayPolicy.recordingAutoPlay(
            state,
            kind: .dailyGreeting,
            eventId: AutoPlayPolicy.greetingEventId(businessDate: today),
            businessDate: today
        )
        XCTAssertEqual(state.ordinaryAutoPlayCount, 2)
        XCTAssertFalse(
            AutoPlayPolicy.shouldAutoPlayDailyGreeting(
                businessDate: today,
                dadNote: nil,
                state: state,
                environment: idle
            )
        )

        state.ordinaryAutoPlayCount = 3
        XCTAssertFalse(
            AutoPlayPolicy.shouldAutoPlayDailyGreeting(
                businessDate: today,
                dadNote: nil,
                state: AutoPlayDayState(businessDate: today, ordinaryAutoPlayCount: 3),
                environment: idle
            )
        )
        XCTAssertFalse(
            AutoPlayPolicy.shouldAutoPlayCheckin(
                businessDate: today,
                state: AutoPlayDayState(businessDate: today, ordinaryAutoPlayCount: 3),
                environment: idle
            )
        )
    }

    func testPersonalBestIsIndependentOfOrdinaryCapButDeduped() {
        let busyOrdinary = AutoPlayDayState(businessDate: today, ordinaryAutoPlayCount: 3)
        XCTAssertTrue(
            AutoPlayPolicy.shouldAutoPlayPersonalBest(
                eventId: "evt-1",
                businessDate: today,
                state: busyOrdinary,
                environment: idle
            )
        )
        let recorded = AutoPlayPolicy.recordingAutoPlay(
            busyOrdinary,
            kind: .personalBest,
            eventId: AutoPlayPolicy.personalBestEventId("evt-1"),
            businessDate: today
        )
        XCTAssertEqual(recorded.ordinaryAutoPlayCount, 3)
        XCTAssertFalse(
            AutoPlayPolicy.shouldAutoPlayPersonalBest(
                eventId: "evt-1",
                businessDate: today,
                state: recorded,
                environment: idle
            )
        )
        XCTAssertFalse(AutoPlayPolicy.countsTowardAutoPlayLimit(.personalBest))
        XCTAssertTrue(AutoPlayPolicy.countsTowardAutoPlayLimit(.dailyGreeting))
        XCTAssertTrue(AutoPlayPolicy.countsTowardAutoPlayLimit(.checkin))
    }

    func testDadNoteManualPlayDoesNotUseAutoPlayKinds() {
        XCTAssertEqual(AutoPlayKind.dailyGreeting.rawValue, "dailyGreeting")
        XCTAssertNotEqual(AutoPlayKind.dailyGreeting.rawValue, "dadNote")
        let before = AutoPlayDayState.empty(date: today)
        XCTAssertEqual(before.ordinaryAutoPlayCount, 0)
        XCTAssertTrue(before.playedEventIds.isEmpty)
    }

    func testCelebrationAutoPlaySkippedWhenMuted() {
        let muted = AutoPlayEnvironment(isMuted: true)
        XCTAssertFalse(
            AutoPlayPolicy.shouldAutoPlayCheckin(
                businessDate: today,
                state: .empty(date: today),
                environment: muted
            )
        )
        XCTAssertFalse(
            AutoPlayPolicy.shouldAutoPlayPersonalBest(
                eventId: "evt-1",
                businessDate: today,
                state: .empty(date: today),
                environment: muted
            )
        )
        XCTAssertTrue(
            AutoPlayPolicy.shouldAutoPlayCheckin(
                businessDate: today,
                state: .empty(date: today),
                environment: idle
            )
        )
        XCTAssertTrue(
            AutoPlayPolicy.shouldAutoPlayPersonalBest(
                eventId: "evt-1",
                businessDate: today,
                state: .empty(date: today),
                environment: idle
            )
        )
    }

    func testCheckinAutoPlayRecordsOnceAndCountsTowardOrdinaryLimit() {
        let eventId = AutoPlayPolicy.checkinEventId(businessDate: today)
        let recorded = AutoPlayPolicy.recordingAutoPlay(
            .empty(date: today),
            kind: .checkin,
            eventId: eventId,
            businessDate: today
        )
        XCTAssertEqual(recorded.checkinCount, 1)
        XCTAssertEqual(recorded.ordinaryAutoPlayCount, 1)
        XCTAssertTrue(recorded.hasPlayed(eventId))
        XCTAssertFalse(
            AutoPlayPolicy.shouldAutoPlayCheckin(
                businessDate: today,
                state: recorded,
                environment: idle
            )
        )
        let replay = AutoPlayPolicy.recordingAutoPlay(
            recorded,
            kind: .checkin,
            eventId: eventId,
            businessDate: today
        )
        XCTAssertEqual(replay, recorded)
    }

    func testPersonalBestAutoPlayRecordsEventIdWithoutOrdinaryCount() {
        let recorded = AutoPlayPolicy.recordingAutoPlay(
            .empty(date: today),
            kind: .personalBest,
            eventId: AutoPlayPolicy.personalBestEventId("evt-9"),
            businessDate: today
        )
        XCTAssertEqual(recorded.ordinaryAutoPlayCount, 0)
        XCTAssertEqual(recorded.checkinCount, 0)
        XCTAssertTrue(recorded.hasPlayed("pb:evt-9"))
        XCTAssertFalse(
            AutoPlayPolicy.shouldAutoPlayPersonalBest(
                eventId: "evt-9",
                businessDate: today,
                state: recorded,
                environment: idle
            )
        )
        XCTAssertTrue(
            AutoPlayPolicy.shouldAutoPlayPersonalBest(
                eventId: "evt-10",
                businessDate: today,
                state: recorded,
                environment: idle
            )
        )
        XCTAssertTrue(
            AutoPlayPolicy.shouldAutoPlayCheckin(
                businessDate: today,
                state: recorded,
                environment: idle
            )
        )
    }

    func testDateRolloverClearsYesterdayRecord() {
        let yesterday = AutoPlayPolicy.recordingAutoPlay(
            .empty(date: "2026-12-25"),
            kind: .dailyGreeting,
            eventId: AutoPlayPolicy.greetingEventId(businessDate: "2026-12-25"),
            businessDate: "2026-12-25"
        )
        let todayState = AutoPlayPolicy.normalized(yesterday, today: today)
        XCTAssertEqual(todayState, .empty(date: today))
        XCTAssertTrue(
            AutoPlayPolicy.shouldAutoPlayDailyGreeting(
                businessDate: today,
                dadNote: nil,
                state: yesterday,
                environment: idle
            )
        )
    }

    private func note(content: String?, hasAudio: Bool) -> DadNoteDTO {
        DadNoteDTO(
            id: "n1",
            targetDate: BusinessDate(iso: today)!,
            contentType: hasAudio ? "TEXT_VOICE" : "TEXT",
            content: content,
            hasAudio: hasAudio,
            audioMediaId: hasAudio ? "m1" : nil,
            durationSec: hasAudio ? 4 : nil,
            transcriptAvailable: false,
            transcript: nil,
            readAt: nil,
            playedAt: nil,
            version: 1
        )
    }
}
