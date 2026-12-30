import Foundation

/// The statute a documentation-mode version is checked against. Germany is the default and the
/// only set before 1.1, so every older version decodes to it.
public enum RuleSet: String, Codable, CaseIterable, Sendable {
    case germany, austria, switzerland

    /// Short name of the statute, as in the statement's column and the legal notice.
    public var lawAbbreviation: String {
        switch self {
        case .germany: return "ArbZG"
        case .austria: return "AZG"
        case .switzerland: return "ArG"
        }
    }

    /// The limits of this set, taken from the law texts (see docs/rule-sets.md for article numbers).
    public var limits: LegalLimits {
        switch self {
        case .germany: return .germany
        case .austria: return .austria
        case .switzerland: return .switzerland
        }
    }
}

/// A break the statute asks for once working time passes `over` seconds.
public struct BreakStage: Hashable, Sendable {
    public var over: Int
    public var required: Int
}

/// The numbers the checks compare against. A nil limit is not checked for that set.
public struct LegalLimits: Hashable, Sendable {
    /// Legal work above this is a violation (hard daily maximum).
    public var maxDailySeconds: Int?
    /// Legal work above this is a hint (the usual daily working time is exceeded).
    public var longDaySeconds: Int?
    /// Ascending; the stage with the highest `over` below the day's work applies.
    public var breakStages: [BreakStage]
    /// A pause shorter than this does not count as a break part.
    /// The working time from which asking about travel time matters: the daily maximum, or 8 h where
    /// the law has none.
    public var travelQuestionSeconds: Int { maxDailySeconds ?? longDaySeconds ?? 28_800 }

    public var minimumBreakPart: Int
    /// Legal work without a break above this is a violation; nil = no such rule.
    public var maxContinuousSeconds: Int?
    public var restSeconds: Int
    /// Rest below `restSeconds` but not below this is only a hint (allowed once a week under the law).
    public var reducedRestFloorSeconds: Int?
    public var freeSundaysPerYear: Int?
    /// The 24-week average per Werktag and the replacement-rest obligations are German rules.
    public var isGermanSundayRegime: Bool
    /// Legal work above this in a calendar week is a violation; nil = not checked.
    public var weeklyMaxSeconds: Int?

    /// The break a day with `work` seconds of legal work must have.
    public func requiredBreak(forWork work: Int) -> Int {
        breakStages.last { work > $0.over }?.required ?? 0
    }

    /// Longest legal work that needs no break (the first stage), for texts and placing breaks.
    public var firstBreakOver: Int { breakStages.first?.over ?? Int.max }

    /// § 3, 4, 5, 9, 10, 11 ArbZG.
    static let germany = LegalLimits(
        maxDailySeconds: 36_000, longDaySeconds: 28_800,
        breakStages: [BreakStage(over: 21_600, required: 1_800), BreakStage(over: 32_400, required: 2_700)],
        minimumBreakPart: 900, maxContinuousSeconds: 21_600, restSeconds: 39_600, reducedRestFloorSeconds: nil,
        freeSundaysPerYear: 15, isGermanSundayRegime: true, weeklyMaxSeconds: nil)

    /// § 3, 9, 11, 12 AZG. No fixed continuous-work rule: § 11 only asks for the pause when the day
    /// passes six hours; the pause may be split into 2 × 15 or 3 × 10 minutes.
    static let austria = LegalLimits(
        maxDailySeconds: 43_200, longDaySeconds: 28_800,
        breakStages: [BreakStage(over: 21_600, required: 1_800)],
        minimumBreakPart: 600, maxContinuousSeconds: nil, restSeconds: 39_600, reducedRestFloorSeconds: nil,
        freeSundaysPerYear: nil, isGermanSundayRegime: false, weeklyMaxSeconds: 216_000)

    /// Art. 9, 15, 15a ArG. The ArG has no daily maximum for day work (the 14-hour span of Art. 10
    /// Abs. 3 is not checked yet); the weekly maximum is 45 h for office staff and technical and other
    /// employees, 50 h for all others (set by `ComplianceRules.weeklyLimitSeconds`).
    static let switzerland = LegalLimits(
        maxDailySeconds: nil, longDaySeconds: nil,
        breakStages: [BreakStage(over: 19_800, required: 900), BreakStage(over: 25_200, required: 1_800),
                      BreakStage(over: 32_400, required: 3_600)],
        minimumBreakPart: 900, maxContinuousSeconds: nil, restSeconds: 39_600, reducedRestFloorSeconds: 28_800,
        freeSundaysPerYear: nil, isGermanSundayRegime: false, weeklyMaxSeconds: 162_000)
}
