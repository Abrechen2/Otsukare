import XCTest
@testable import OtsukareCore

final class ShiftForecastTests: XCTestCase {
    private func forecast(_ minute: Int, target: Int = 480, taken: Int = 0, auto: Bool = true) -> ShiftForecast? {
        let work = (minute - 480 - taken) * 60
        let account = DayAccount(targetSeconds: target * 60, workSeconds: work, creditSeconds: work)
        return ShiftForecast(account: account, start: 480 * 60, now: minute * 60,
                             taken: taken * 60, automaticStart: auto ? 720 * 60 : nil)
    }

    func testAutomaticBreakCountsOnce() {
        for minute in [500, 720, 735, 750, 900, 990] {
            XCTAssertEqual(forecast(minute)?.finish, 990 * 60)
        }
        XCTAssertEqual(forecast(735)?.workedSeconds, 240 * 60)
        XCTAssertEqual(forecast(900)?.workedSeconds, 390 * 60)
    }

    func testManualBreakAndThresholds() {
        XCTAssertEqual(forecast(800, taken: 45, auto: false)?.finish, 1005 * 60)
        XCTAssertEqual(forecast(800, taken: 15, auto: false)?.remainingBreak, 900)
        XCTAssertEqual(forecast(600, target: 360)?.finish, 840 * 60)
        XCTAssertEqual(forecast(600, target: 570)?.finish, 1095 * 60)
        XCTAssertNil(forecast(600, target: 0))
    }
}
