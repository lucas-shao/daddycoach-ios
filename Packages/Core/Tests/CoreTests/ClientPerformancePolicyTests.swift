import Algorithms
import Domain
import Wire
import XCTest

final class ClientPerformancePolicyTests: XCTestCase {
    func testPersistedAvatarMediaIdTrimsAndRejectsBlank() {
        XCTAssertEqual(ClientPerformancePolicy.persistedAvatarMediaId(" media-avatar "), "media-avatar")
        XCTAssertNil(ClientPerformancePolicy.persistedAvatarMediaId("  "))
        XCTAssertNil(ClientPerformancePolicy.persistedAvatarMediaId(nil))
    }

    func testAvatarReplaceOnlyWhenMediaIdChangesOrImageMissing() {
        XCTAssertFalse(
            ClientPerformancePolicy.shouldReplaceAvatar(
                previousMediaId: "m1",
                nextMediaId: "m1",
                hasImage: true
            )
        )
        XCTAssertTrue(
            ClientPerformancePolicy.shouldReplaceAvatar(
                previousMediaId: "m1",
                nextMediaId: "m2",
                hasImage: true
            )
        )
        XCTAssertTrue(
            ClientPerformancePolicy.shouldReplaceAvatar(
                previousMediaId: "m1",
                nextMediaId: "m1",
                hasImage: false
            )
        )
        XCTAssertTrue(
            ClientPerformancePolicy.shouldReplaceAvatar(
                previousMediaId: "m1",
                nextMediaId: nil,
                hasImage: true
            )
        )
    }

    func testThumbnailUsesCelebrationPointsAndScreenScale() {
        XCTAssertEqual(ClientPerformancePolicy.dadImageThumbnailPoints(requestedPoints: 90), 192)
        XCTAssertEqual(ClientPerformancePolicy.thumbnailMaxPixelSize(displayPoints: 192, scale: 2), 384)
    }

    func testWeekCheckInMonthsIncludeBothSidesOfCrossMonthWeek() {
        let newYear = BusinessDate(iso: "2027-01-01")!
        let months = ClientPerformancePolicy.weekCheckInMonths(today: newYear)
        XCTAssertEqual(months.map(\.iso), ["2026-12", "2027-01"])

        let midDecember = BusinessDate(iso: "2026-12-26")!
        XCTAssertEqual(
            ClientPerformancePolicy.weekCheckInMonths(today: midDecember).map(\.iso),
            ["2026-12"]
        )
    }

    func testCelebrationPhotoKeepsCachedImageAndClearsOnlyWhenSwitchMisses() {
        XCTAssertTrue(
            ClientPerformancePolicy.shouldKeepCelebrationPhoto(
                currentHasImage: true,
                cachedCandidateAvailable: true,
                switchingToUncachedDifferentPhoto: false
            )
        )
        XCTAssertTrue(
            ClientPerformancePolicy.shouldKeepCelebrationPhoto(
                currentHasImage: true,
                cachedCandidateAvailable: false,
                switchingToUncachedDifferentPhoto: false
            )
        )
        XCTAssertFalse(
            ClientPerformancePolicy.shouldKeepCelebrationPhoto(
                currentHasImage: true,
                cachedCandidateAvailable: false,
                switchingToUncachedDifferentPhoto: true
            )
        )
        XCTAssertFalse(
            ClientPerformancePolicy.shouldKeepCelebrationPhoto(
                currentHasImage: false,
                cachedCandidateAvailable: false,
                switchingToUncachedDifferentPhoto: false
            )
        )
    }

    func testBusinessDatePrefersHomeThenBootstrapThenPersisted() {
        XCTAssertEqual(
            ClientPerformancePolicy.resolvedBusinessDateISO(
                homeISO: "2026-12-26",
                bootstrapISO: "2026-12-25",
                persistedISO: "2026-12-24",
                localISO: "2026-12-27"
            ),
            "2026-12-26"
        )
        XCTAssertEqual(
            ClientPerformancePolicy.resolvedBusinessDateISO(
                homeISO: nil,
                bootstrapISO: nil,
                persistedISO: "2026-12-26",
                localISO: "2026-12-27"
            ),
            "2026-12-26"
        )
    }

    func testActivityTypeRefreshAwaitsOnlyWhenCatalogEmpty() {
        XCTAssertTrue(ClientPerformancePolicy.shouldAwaitActivityTypeRefresh(catalogIsEmpty: true))
        XCTAssertFalse(ClientPerformancePolicy.shouldAwaitActivityTypeRefresh(catalogIsEmpty: false))
    }

    func testDayDetailBackfillSkippedWhenActivitiesAlreadyEnriched() {
        XCTAssertFalse(ClientPerformancePolicy.shouldBackfillDayActivities([]))
        let enriched = CheckInActivityDTO(
            id: "r1",
            activityTypeId: "rope",
            value: 20,
            unit: "个",
            completedAt: "2026-12-26T18:00:00+08:00",
            businessDate: BusinessDate(iso: "2026-12-26"),
            source: "extra",
            planItemId: nil,
            metricType: "count"
        )
        XCTAssertTrue(ClientPerformancePolicy.dayDetailActivitiesAreEnriched([enriched]))
        XCTAssertFalse(ClientPerformancePolicy.shouldBackfillDayActivities([enriched]))

        let legacy = CheckInActivityDTO(
            id: "r2",
            activityTypeId: "rope",
            value: 20,
            unit: "个",
            completedAt: "2026-12-26T18:00:00+08:00"
        )
        XCTAssertTrue(ClientPerformancePolicy.shouldBackfillDayActivities([legacy]))
    }

    func testDayDetailNeverFetchesDadNoteOrHomeFallbacks() {
        XCTAssertFalse(ClientPerformancePolicy.shouldFetchDadNoteFallback(dadNote: nil))
        XCTAssertFalse(ClientPerformancePolicy.shouldFetchHomeForDayDetail(incompleteReasons: nil))
        XCTAssertFalse(ClientPerformancePolicy.shouldFetchHomeForDayDetail(incompleteReasons: []))
        XCTAssertTrue(ClientPerformancePolicy.incompleteReasonsArePresent([]))
        XCTAssertFalse(ClientPerformancePolicy.incompleteReasonsArePresent(nil))
    }

    func testRecordPageRefreshesTodayRecordsOnlyWhenEditingMissingLocalRecord() {
        XCTAssertFalse(
            ClientPerformancePolicy.shouldRefreshTodayRecordsForRecordPage(
                isEditing: false,
                editingRecordMissingLocally: false
            )
        )
        XCTAssertFalse(
            ClientPerformancePolicy.shouldRefreshTodayRecordsForRecordPage(
                isEditing: true,
                editingRecordMissingLocally: false
            )
        )
        XCTAssertTrue(
            ClientPerformancePolicy.shouldRefreshTodayRecordsForRecordPage(
                isEditing: true,
                editingRecordMissingLocally: true
            )
        )
    }

    func testAdjacentDatesAndStaleDayDetailGuard() {
        let date = BusinessDate(iso: "2026-12-26")!
        XCTAssertEqual(
            ClientPerformancePolicy.adjacentBusinessDates(around: date).map(\.iso),
            ["2026-12-25", "2026-12-27"]
        )
        XCTAssertTrue(
            ClientPerformancePolicy.shouldApplyDayDetailResponse(
                requestedDateISO: "2026-12-26",
                selectedDateISO: "2026-12-26",
                generation: 2,
                currentGeneration: 2
            )
        )
        XCTAssertFalse(
            ClientPerformancePolicy.shouldApplyDayDetailResponse(
                requestedDateISO: "2026-12-25",
                selectedDateISO: "2026-12-26",
                generation: 1,
                currentGeneration: 1
            )
        )
        XCTAssertFalse(
            ClientPerformancePolicy.shouldApplyDayDetailResponse(
                requestedDateISO: "2026-12-26",
                selectedDateISO: "2026-12-26",
                generation: 1,
                currentGeneration: 2
            )
        )
    }
}
