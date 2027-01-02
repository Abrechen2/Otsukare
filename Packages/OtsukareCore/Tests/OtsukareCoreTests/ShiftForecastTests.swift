import XCTest
@testable import OtsukareCore

final class ShiftForecastTests: XCTestCase {
    private func forecast(_ minute: Int, target: Int = 480, taken: Int = 0, auto: Bool = true,
                          limits: LegalLimits = RuleSet.germany.limits) -> ShiftForecast? {
        let work = (minute - 480 - taken) * 60
        let account = DayAccount(targetSeconds: target * 60, workSeconds: work, creditSeconds: work)
        return ShiftForecast(account: account, start: 480 * 60, now: minute * 60,
                             taken: taken * 60, automaticStart: auto ? 720 * 60 : nil, limits: limits)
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

    /// A 9.5 h day: 45 min break in Germany, 30 min in Austria (one stage), 60 min in Switzerland (over 9 h).
    func testBreakFollowsTheRuleSetOfTheDay() {
        XCTAssertEqual(forecast(600, target: 570, auto: false, limits: RuleSet.germany.limits)?.finish, 1095 * 60)
        XCTAssertEqual(forecast(600, target: 570, auto: false, limits: RuleSet.austria.limits)?.finish, 1080 * 60)
        XCTAssertEqual(forecast(600, target: 570, auto: false, limits: RuleSet.switzerland.limits)?.finish, 1110 * 60)
    }

    /// A 5 h 40 min day needs no break in Germany but 15 min in Switzerland (over 5.5 h).
    func testShortDayBreakOnlyInSwitzerland() {
        XCTAssertEqual(forecast(600, target: 340, auto: false, limits: RuleSet.germany.limits)?.finish, 820 * 60)
        XCTAssertEqual(forecast(600, target: 340, auto: false, limits: RuleSet.switzerland.limits)?.finish, 835 * 60)
    }

    func testAutomaticBreakUsesTheRuleSet() {
        // 8:00-17:45 is 9.75 h: Germany 45 min, Austria 30 min; the Austrian break is never split.
        let german = AutoBreak.breaks(start: 480 * 60, end: 1065 * 60, preferredStart: 720 * 60, limits: RuleSet.germany.limits)
        XCTAssertEqual(german.reduce(0) { $0 + $1.seconds }, 45 * 60)
        let austrian = AutoBreak.breaks(start: 480 * 60, end: 1065 * 60, preferredStart: 720 * 60, limits: RuleSet.austria.limits)
        XCTAssertEqual(austrian.map(\.seconds), [30 * 60])
        // Switzerland needs its first break by 5.5 h after the start.
        let swiss = AutoBreak.breaks(start: 480 * 60, end: 900 * 60, preferredStart: 900 * 60, limits: RuleSet.switzerland.limits)
        XCTAssertEqual(swiss.first?.startSeconds, 480 * 60 + 19_800)
    }
}
