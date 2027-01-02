import Foundation

/// Statutory break placed automatically when a stamped day ends without a stamped break.
/// Times are seconds of the entry's day; the result stays unconfirmed until the user accepts it.
public enum AutoBreak {
    private static let hour = 3600

    /// 30 min for more than 6 h of work, 45 min when more than 9 h would remain after 30 min.
    /// One break at `preferredStart`, moved to `start + 6h` when later and never before `start + 1h`.
    /// When more than 6 h of work would still follow it, a 15-minute part is split off and placed
    /// 6 h after the first part.
    public static func breaks(start: Int, end: Int, preferredStart: Int,
                              limits: LegalLimits = ComplianceRules().limits) -> [BreakInterval] {
        let required = requiredBreak(forSpan: end - start, limits: limits)
        guard required > 0 else { return [] }

        let first = place(min(preferredStart, start + limits.firstBreakOver), length: required, start: start, end: end)
        // Only a law with a continuous-work limit (Germany) splits a part off to break up a long rest of the day.
        guard let continuous = limits.maxContinuousSeconds, end - (first + required) > continuous else {
            return [interval(first, required)]
        }
        let part = limits.minimumBreakPart
        let firstLength = required - part
        let second = place(first + firstLength + continuous, length: part, start: start, end: end)
        return [interval(first, firstLength), interval(second, part)]
    }

    /// The break a block of `span` seconds needs, counted so that the work left after the lower stages'
    /// break still passes the next stage (Germany: 45 min when more than 9 h remain after 30 min).
    public static func requiredBreak(forSpan span: Int, limits: LegalLimits) -> Int {
        var required = 0
        var previous = 0
        for stage in limits.breakStages {
            if span - previous > stage.over { required = stage.required }
            previous = stage.required
        }
        return required
    }

    /// Not earlier than one hour after the start and ending inside the entry.
    private static func place(_ candidate: Int, length: Int, start: Int, end: Int) -> Int {
        max(start + hour, min(candidate, end - length))
    }

    private static func interval(_ start: Int, _ length: Int) -> BreakInterval {
        BreakInterval(startSeconds: start, endSeconds: start + length, isAutomatic: true, confirmed: false)
    }
}
