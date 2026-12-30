import XCTest
@testable import OtsukareCore

/// The rule sets against the law texts: ArbZG (Germany), AZG (Austria), ArG (Switzerland).
final class RuleSetTests: XCTestCase {
    private let berlin = ReferenceMonth.berlin
    private func t(_ hours: Int, _ minutes: Int = 0) -> Int { ReferenceMonth.t(hours, minutes) }
    /// Monday 4 January 2027.
    private let monday = LocalDate(2027, 1, 4)

    private func settings(_ set: RuleSet, weekly: Int? = nil) -> Settings {
        var rules = ComplianceRules()
        rules.ruleSet = set
        rules.weeklyLimitSeconds = weekly
        var settings = Settings.default
        settings.schedule = ReferenceMonth.schedule
        settings.compliance = CompliancePolicy(
            versions: [PolicyVersion(documentationFrom: LocalDate(2027, 1, 1), accountRulesFrom: LocalDate(2027, 1, 1),
                                     rules: rules)])
        return settings
    }

    private func day(_ date: LocalDate, _ start: Int, _ end: Int, breaks: [(Int, Int)] = []) -> DayRecord {
        DayRecord(date: date, targetSeconds: 0,
                  entries: [ReferenceMonth.work(start, end, breaks: breaks, place: "Büro")])
    }

    private func findings(_ set: RuleSet, _ days: [DayRecord], on date: LocalDate, weekly: Int? = nil) -> [Finding] {
        let index = Dictionary(days.map { ($0.date, $0) }, uniquingKeysWith: { _, last in last })
        return ComplianceCheck.findings(for: date, days: index, settings: settings(set, weekly: weekly), homeZone: berlin,
                                        now: Timeline.instant(t(12), on: date.adding(days: 30), zone: berlin))
    }

    private func codes(_ set: RuleSet, _ days: [DayRecord], on date: LocalDate, weekly: Int? = nil) -> [FindingCode] {
        findings(set, days, on: date, weekly: weekly).map(\.code)
    }

    // MARK: Limits as in the law texts

    func testLimitsMatchTheStatutes() {
        // § 3, § 4, § 5 ArbZG
        XCTAssertEqual(RuleSet.germany.limits.maxDailySeconds, t(10))
        XCTAssertEqual(RuleSet.germany.limits.breakStages.map(\.required), [t(0, 30), t(0, 45)])
        // § 9 Abs. 1, § 11 Abs. 1, § 12 Abs. 1 AZG
        XCTAssertEqual(RuleSet.austria.limits.maxDailySeconds, t(12))
        XCTAssertEqual(RuleSet.austria.limits.weeklyMaxSeconds, t(60))
        XCTAssertEqual(RuleSet.austria.limits.breakStages, [BreakStage(over: t(6), required: t(0, 30))])
        XCTAssertEqual(RuleSet.austria.limits.restSeconds, t(11))
        // Art. 9 Abs. 1 lit. a, Art. 15, Art. 15a ArG
        XCTAssertNil(RuleSet.switzerland.limits.maxDailySeconds)
        XCTAssertEqual(RuleSet.switzerland.limits.weeklyMaxSeconds, t(45))
        XCTAssertEqual(RuleSet.switzerland.limits.breakStages.map(\.over), [t(5, 30), t(7), t(9)])
        XCTAssertEqual(RuleSet.switzerland.limits.breakStages.map(\.required), [t(0, 15), t(0, 30), t(1)])
        XCTAssertEqual(RuleSet.switzerland.limits.reducedRestFloorSeconds, t(8))
    }

    // MARK: Daily maximum

    func testAustriaAllowsElevenHoursButNotMoreThanTwelve() {
        let eleven = [day(monday, t(7), t(18, 30), breaks: [(t(12), t(12, 30))])]
        XCTAssertFalse(codes(.austria, eleven, on: monday).contains(.maxDaily))
        XCTAssertTrue(codes(.germany, eleven, on: monday).contains(.maxDaily))
        let twelveAndAMinute = [day(monday, t(6), t(18, 31), breaks: [(t(12), t(12, 30))])]
        XCTAssertTrue(codes(.austria, twelveAndAMinute, on: monday).contains(.maxDaily))
    }

    func testSwitzerlandHasNoDailyMaximumForDayWork() {
        let long = [day(monday, t(6), t(20, 30), breaks: [(t(12), t(13))])]
        XCTAssertFalse(codes(.switzerland, long, on: monday).contains(.maxDaily))
    }

    // MARK: Breaks

    func testAustriaBreakAfterSixHoursInPartsOfTenMinutes() {
        let none = [day(monday, t(8), t(14, 30))]
        XCTAssertTrue(codes(.austria, none, on: monday).contains(.breakTotal))
        // § 11 Abs. 1 AZG: three pauses of ten minutes replace the half hour.
        let threeParts = [day(monday, t(8), t(15), breaks: [(t(10), t(10, 10)), (t(12), t(12, 10)), (t(14), t(14, 10))])]
        XCTAssertFalse(codes(.austria, threeParts, on: monday).contains(.breakTotal))
        // The German rule does not count parts under 15 minutes.
        XCTAssertTrue(codes(.germany, threeParts, on: monday).contains(.breakTotal))
    }

    func testAustriaNeedsNoLongerBreakAfterNineHours() {
        let nineAndAHalf = [day(monday, t(7), t(17), breaks: [(t(12), t(12, 30))])]
        XCTAssertFalse(codes(.austria, nineAndAHalf, on: monday).contains(.breakTotal))
        XCTAssertTrue(codes(.germany, nineAndAHalf, on: monday).contains(.breakTotal))
    }

    func testSwitzerlandBreakStages() {
        // Art. 15 Abs. 1 ArG: 15 min over 5.5 h, 30 min over 7 h, 60 min over 9 h.
        let fiveForty = [day(monday, t(8), t(13, 40))]
        XCTAssertTrue(codes(.switzerland, fiveForty, on: monday).contains(.breakTotal))
        let withQuarter = [day(monday, t(8), t(13, 55), breaks: [(t(10), t(10, 15))])]
        XCTAssertFalse(codes(.switzerland, withQuarter, on: monday).contains(.breakTotal))
        let sevenTen = [day(monday, t(8), t(15, 25), breaks: [(t(12), t(12, 15))])]
        XCTAssertTrue(codes(.switzerland, sevenTen, on: monday).contains(.breakTotal))
        let nineTen = [day(monday, t(7), t(16, 40), breaks: [(t(12), t(12, 30))])]
        XCTAssertTrue(codes(.switzerland, nineTen, on: monday).contains(.breakTotal))
        let nineTenHour = [day(monday, t(7), t(17, 10), breaks: [(t(12), t(13))])]
        XCTAssertFalse(codes(.switzerland, nineTenHour, on: monday).contains(.breakTotal))
    }

    // MARK: Rest

    func testRestAustriaElevenHours() {
        let days = [day(monday, t(8), t(20)), day(monday.adding(days: 1), t(6), t(14, 30), breaks: [(t(10), t(10, 30))])]
        let next = monday.adding(days: 1)
        let finding = findings(.austria, days, on: next).first { $0.code == .restPeriod }
        XCTAssertEqual(finding?.seconds, t(10))
        XCTAssertEqual(finding?.severity, .violation)
    }

    func testRestSwitzerlandMayShrinkToEightHoursSometimes() {
        let next = monday.adding(days: 1)
        let nineHours = [day(monday, t(8), t(18)), day(next, t(3), t(10))]
        let hint = findings(.switzerland, nineHours, on: next).first { $0.code == .restPeriod }
        XCTAssertEqual(hint?.severity, .hint, "Art. 15a Abs. 2 ArG allows 8 h once a week")
        let sevenHours = [day(monday, t(8), t(20)), day(next, t(3), t(10))]
        let violation = findings(.switzerland, sevenHours, on: next).first { $0.code == .restPeriod }
        XCTAssertEqual(violation?.severity, .violation)
    }

    // MARK: Weekly maximum

    private func week(hoursPerDay: Int, days: Int) -> [DayRecord] {
        (0..<days).map { offset in
            day(monday.adding(days: offset), t(5), t(5 + hoursPerDay, 30), breaks: [(t(10), t(10, 30))])
        }
    }

    func testAustriaWeeklyMaximumIsReportedOnceOnTheCrossingDay() {
        var days = week(hoursPerDay: 12, days: 5)
        days.append(day(monday.adding(days: 5), t(8), t(9)))
        let saturday = monday.adding(days: 5)
        XCTAssertFalse(codes(.austria, days, on: monday.adding(days: 4)).contains(.weeklyMax), "60 h is allowed")
        XCTAssertTrue(codes(.austria, days, on: saturday).contains(.weeklyMax))
        days.append(day(monday.adding(days: 6), t(8), t(9)))
        XCTAssertFalse(codes(.austria, days, on: monday.adding(days: 6)).contains(.weeklyMax), "reported once per week")
    }

    func testSwitzerlandWeeklyMaximumDependsOnTheGroup() {
        let days = week(hoursPerDay: 9, days: 5) + [day(monday.adding(days: 5), t(8), t(9))] // 46 h
        let saturday = monday.adding(days: 5)
        XCTAssertTrue(codes(.switzerland, days, on: saturday).contains(.weeklyMax), "45 h for office staff")
        XCTAssertFalse(codes(.switzerland, days, on: saturday, weekly: t(50)).contains(.weeklyMax), "50 h for the others")
    }

    func testGermanyHasNoWeeklyFinding() {
        let days = week(hoursPerDay: 12, days: 6)
        XCTAssertFalse(codes(.germany, days, on: monday.adding(days: 5)).contains(.weeklyMax))
    }

    // MARK: German-only rules

    func testSundayRegimeIsGermanOnly() {
        let sunday = monday.adding(days: 6)
        let days = [day(sunday, t(8), t(12))]
        let index = Dictionary(days.map { ($0.date, $0) }, uniquingKeysWith: { _, last in last })
        for set in [RuleSet.austria, .switzerland] {
            XCTAssertTrue(RestObligations.all(days: days, settings: settings(set), homeZone: berlin).isEmpty, "\(set)")
            XCTAssertFalse(codes(set, days, on: sunday).contains(.freeSundays))
            _ = index
        }
        XCTAssertEqual(RestObligations.all(days: days, settings: settings(.germany), homeZone: berlin).count, 1)
    }

    // MARK: Storage

    func testRuleSetIsStoredAndOlderFilesReadAsGerman() throws {
        var rules = ComplianceRules()
        XCTAssertEqual(rules.ruleSet, .germany)
        rules.ruleSet = .austria
        let decoded = try JSONDecoder().decode(ComplianceRules.self, from: JSONEncoder().encode(rules))
        XCTAssertEqual(decoded.ruleSet, .austria)
        let old = try JSONDecoder().decode(ComplianceRules.self, from: Data("{}".utf8))
        XCTAssertEqual(old.ruleSet, .germany)
    }

    func testOtherRuleSetsNeedFormatVersionThree() throws {
        let german = Snapshot(settings: settings(.germany), days: [])
        XCTAssertEqual(german.version, 2)
        let swiss = Snapshot(settings: settings(.switzerland), days: [])
        XCTAssertEqual(swiss.version, 3, "an older app would judge those days by German limits")
        XCTAssertEqual(try Snapshot.decode(swiss.encoded()).settings.compliance?.versions.first?.rules.ruleSet, .switzerland)
    }

    func testQuickCheckFollowsTheRuleSet() {
        let hours = { (h: Int) in h * 3600 }
        // 6:00-17:30 with 45 min break = 10:45 work: over 10 h in Germany, fine in Austria.
        let german = Presets.check(start: hours(6), end: hours(17) + 1800, breakSeconds: 2700)
        XCTAssertEqual(german.problem, .overTenHours)
        let austrian = Presets.check(start: hours(6), end: hours(17) + 1800, breakSeconds: 2700, limits: RuleSet.austria.limits)
        XCTAssertNil(austrian.problem)
        // Switzerland asks 15 min from 5.5 h, so 6 h with 10 min is too short.
        let swiss = Presets.check(start: hours(8), end: hours(14) + 600, breakSeconds: 600, limits: RuleSet.switzerland.limits)
        XCTAssertEqual(swiss.problem, .breakTooShort(required: 900))
    }
}
