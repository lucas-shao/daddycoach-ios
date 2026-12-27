import Domain
import Wire
import XCTest

final class GrowthDayDetailContractTests: XCTestCase {
    func testIncompleteReasonsDistinguishesOmittedEmptyAndPresent() throws {
        let omitted = try decodeDetail("""
        {
          "businessDate":"2026-12-26",
          "checkIn":{"status":"pending","plannedCount":1,"completedCount":0},
          "mandatory":[],
          "optional":[],
          "activities":[]
        }
        """)
        XCTAssertNil(omitted.incompleteReasons)
        XCTAssertEqual(omitted.resolvedIncompleteReasons, [])

        let empty = try decodeDetail("""
        {
          "businessDate":"2026-12-26",
          "checkIn":{"status":"pending","plannedCount":1,"completedCount":0},
          "mandatory":[],
          "optional":[],
          "activities":[],
          "incompleteReasons":[]
        }
        """)
        XCTAssertEqual(empty.incompleteReasons, [])
        XCTAssertEqual(empty.resolvedIncompleteReasons, [])

        let present = try decodeDetail("""
        {
          "businessDate":"2026-12-26",
          "checkIn":{"status":"explained","plannedCount":1,"completedCount":0},
          "mandatory":[],
          "optional":[],
          "activities":[],
          "incompleteReasons":[
            {"id":"reason-1","targetItemIds":["p-rd"],"status":"active","version":2,"transcript":"今天作业多","reasonTag":"HOMEWORK"}
          ]
        }
        """)
        XCTAssertEqual(present.incompleteReasons?.count, 1)
        XCTAssertEqual(present.incompleteReasons?.first?.id, "reason-1")
        XCTAssertEqual(present.incompleteReasons?.first?.transcript, "今天作业多")
        XCTAssertEqual(present.resolvedIncompleteReasons.first?.reasonTag, "HOMEWORK")
    }

    func testActivitiesDecodeWithAndWithoutEnrichedRecordFields() throws {
        let legacy = try decodeDetail("""
        {
          "businessDate":"2026-12-26",
          "checkIn":{"status":"partial","plannedCount":1,"completedCount":1},
          "mandatory":[],
          "optional":[],
          "activities":[
            {"id":"r-legacy","activity_type_id":"rope-id","value":20,"unit":"个","completed_at":"2026-12-26T18:00:00+08:00","is_breakthrough":false,"version":1}
          ]
        }
        """)
        XCTAssertEqual(legacy.activities.first?.id, "r-legacy")
        XCTAssertNil(legacy.activities.first?.source)
        XCTAssertNil(legacy.activities.first?.planItemId)
        XCTAssertNil(legacy.activities.first?.businessDate)
        XCTAssertNil(legacy.activities.first?.metricType)

        let enriched = try decodeDetail("""
        {
          "businessDate":"2026-12-26",
          "checkIn":{"status":"partial","plannedCount":1,"completedCount":1},
          "mandatory":[],
          "optional":[],
          "activities":[
            {
              "id":"r-plan",
              "activityTypeId":"reading-id",
              "value":15,
              "unit":"分钟",
              "completedAt":"2026-12-26T18:10:00+08:00",
              "source":"plan",
              "planItemId":"p-rd",
              "businessDate":"2026-12-26",
              "metricType":"minutes",
              "isBreakthrough":false,
              "version":1
            },
            {
              "id":"r-extra",
              "activity_type_id":"rope-id",
              "value":80,
              "unit":"个",
              "completed_at":"2026-12-26T19:00:00+08:00",
              "source":"extra",
              "plan_item_id":null,
              "business_date":"2026-12-26",
              "metric_type":"count",
              "is_breakthrough":true,
              "version":2
            }
          ],
          "incompleteReasons":[]
        }
        """)
        XCTAssertEqual(enriched.activities[0].source, "plan")
        XCTAssertEqual(enriched.activities[0].planItemId, "p-rd")
        XCTAssertEqual(enriched.activities[0].businessDate?.iso, "2026-12-26")
        XCTAssertEqual(enriched.activities[0].metricType, "minutes")
        XCTAssertEqual(enriched.activities[1].source, "extra")
        XCTAssertNil(enriched.activities[1].planItemId)
        XCTAssertEqual(enriched.activities[1].businessDate?.iso, "2026-12-26")
        XCTAssertEqual(enriched.activities[1].metricType, "count")
        XCTAssertEqual(enriched.incompleteReasons, [])
    }

    private func decodeDetail(_ json: String) throws -> CheckInDetailDTO {
        try JSONDecoder().decode(CheckInDetailDTO.self, from: Data(json.utf8))
    }
}
