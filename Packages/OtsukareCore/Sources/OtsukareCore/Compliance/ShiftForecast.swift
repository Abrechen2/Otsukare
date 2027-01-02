/// Estimate for a regular workday. The account includes the open block closed at
/// "now" and actual breaks, but no speculative automatic deduction.
public struct ShiftForecast: Sendable {
    public let workedSeconds: Int
    public let targetSeconds: Int
    public let finish: Int
    public let automatic: [BreakInterval]
    public let remainingBreak: Int

    public init?(account: DayAccount, start: Int, now: Int, taken: Int, automaticStart: Int?,
                 limits: LegalLimits = ComplianceRules().limits) {
        guard account.targetSeconds > 0, now >= start, account.creditSeconds == account.workSeconds else { return nil }
        targetSeconds = account.targetSeconds
        let needed = limits.requiredBreak(forWork: account.targetSeconds)
        let outstanding = max(0, needed - taken)
        let projected = now + max(0, account.targetSeconds - account.workSeconds) + outstanding
        let intervals = automaticStart.map {
            AutoBreak.breaks(start: start, end: projected, preferredStart: $0, limits: limits)
        } ?? []
        automatic = intervals
        let elapsed = intervals.reduce(0) { $0 + max(0, min(now, $1.endSeconds) - $1.startSeconds) }
        workedSeconds = max(0, account.workSeconds - elapsed)
        remainingBreak = max(0, max(outstanding, intervals.reduce(0) { $0 + $1.seconds }) - elapsed)
        finish = now + max(0, targetSeconds - workedSeconds) + remainingBreak
    }
}
