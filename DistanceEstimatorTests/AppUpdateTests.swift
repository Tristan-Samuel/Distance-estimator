import XCTest
@testable import DistanceEstimator

final class AppUpdateTests: XCTestCase {
    func testStatusSentences() {
        let client = AppUpdateClient()
        XCTAssertTrue(client.message(for: UpdateStatus(action: "installed", reason: "", at: "")).contains("Reopen"))
        XCTAssertEqual(
            client.message(for: UpdateStatus(action: "wait", reason: "iPhone is locked", at: "")),
            "iPhone is locked"
        )
        XCTAssertEqual(
            client.message(for: UpdateStatus(action: "requested", reason: "update requested", at: "")),
            "The Pi has the request. Waiting for the install."
        )
        XCTAssertFalse(client.statusIsCurrent(UpdateStatus(action: "installed", reason: "", at: "2026-11-20T20:00:00+00:00"), startedAt: "2026-11-20T21:00:00+00:00"))
        XCTAssertTrue(client.statusIsCurrent(UpdateStatus(action: "installing", reason: "", at: "2026-11-20T21:00:01+00:00"), startedAt: "2026-11-20T21:00:00+00:00"))
    }
}
