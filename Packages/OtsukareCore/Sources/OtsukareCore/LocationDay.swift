import Foundation

/// One stay inside the office geofence; `departure` is nil while still inside.
public struct Visit: Codable, Hashable, Sendable {
    public var arrival: Date
    public var departure: Date?

    public init(arrival: Date, departure: Date?) {
        self.arrival = arrival
        self.departure = departure
    }
}

/// Turns geofence visits into the automatic work entry of a day:
/// start = first arrival, end = last departure, both rounded to 5 minutes; visits under one hour
/// are ignored; odd results are kept but flagged as uncertain.
public enum LocationDay {
    /// Entries of an ordinary day are rounded to five minutes (documented days are exact), so a stay
    /// belongs to an entry when it reaches this far outside the entry's span.
    public static let roundingTolerance = 150

    /// The stays that may still make an entry: those that belong to an automatic entry the user deleted
    /// are left out. A stay belongs to a deleted entry when it overlaps the entry's span; a running entry
    /// takes the stays that had begun when it was deleted. A stay that begins later is a new one, and
    /// stays next to the span stay.
    public static func undismissed(_ visits: [Visit], dismissals: [DismissedAutomaticSpan], calendar: Calendar) -> [Visit] {
        guard !dismissals.isEmpty else { return visits }
        return visits.filter { visit in
            let date = LocalDate(date: visit.arrival, calendar: calendar)
            let arrival = seconds(of: visit.arrival, from: date, calendar: calendar)
            let departure = visit.departure.map { seconds(of: $0, from: date, calendar: calendar) }
            return !dismissals.contains { span in
                guard span.date == date else { return false }
                let end = span.endSeconds ?? seconds(of: span.at, from: date, calendar: calendar)
                let tolerance = span.toleranceSeconds ?? 0
                return arrival <= end + tolerance && (departure ?? Int.max) >= span.startSeconds - tolerance
            }
        }
    }

    /// The entries made from stays (not template proposals) `before` had that `after` lacks: the user deleted
    /// them. Confirming or
    /// changing an entry keeps its id, and a recomputation is not a deletion (it does not pass through here).
    public static func deletedAutomatic(before: DayRecord?, after: DayRecord) -> [TimeEntry] {
        guard let before else { return [] }
        let kept = Set(after.entries.map(\.id))
        return before.entries.filter { $0.isUnconfirmedAutomatic && $0.origin?.source == .location && !kept.contains($0.id) }
    }

    public static let minimumVisit: TimeInterval = 3600
    public static let rounding = 300
    static let longDay = 12 * 3600
    static let earliestStart = 5 * 3600
    static let latestEnd = 22 * 3600

    public static func entry(for date: LocalDate, visits: [Visit], now: Date, calendar: Calendar,
                             schedule: WeekSchedule, region: HolidayRegion,
                             holidayOptions: HolidayOptions = HolidayOptions()) -> TimeEntry? {
        let dayVisits = visits.filter { LocalDate(date: $0.arrival, calendar: calendar) == date }
            .sorted { $0.arrival < $1.arrival }
        let open = dayVisits.last.flatMap { $0.departure == nil ? $0 : nil }
        let counted = dayVisits.filter { visit in
            guard let departure = visit.departure else { return false }
            return departure.timeIntervalSince(visit.arrival) >= minimumVisit
        }
        let relevant = counted + (open.map { [$0] } ?? [])
        guard let first = relevant.min(by: { $0.arrival < $1.arrival }) else { return nil }

        let start = rounded(seconds(of: first.arrival, from: date, calendar: calendar))
        var end: Int?
        if open == nil, let last = counted.compactMap(\.departure).max() {
            end = rounded(seconds(of: last, from: date, calendar: calendar))
        }

        var reasons: [UncertainReason] = []
        if open != nil && LocalDate(date: now, calendar: calendar) != date { reasons.append(.missingEnd) }
        if let end {
            if end > 86400 { reasons.append(.overnight) }
            if end - start > longDay { reasons.append(.longDay) }
        }
        if start < earliestStart || (end ?? 0) > latestEnd { reasons.append(.unusualTime) }
        if schedule.targetSeconds(for: date) == 0 || Holidays.dates(year: date.year, region: region, options: holidayOptions)[date] != nil {
            reasons.append(.nonWorkday)
        }

        return TimeEntry(kind: .work, startSeconds: start, endSeconds: end,
                         breakSeconds: end == nil ? 0 : schedule.days[date.weekday]?.breakSeconds ?? 0,
                         origin: EntryOrigin(source: .location, uncertain: reasons))
    }

    /// Seconds from local midnight of `date` (wall clock, so DST days stay correct); later days add 24 h each.
    static func seconds(of instant: Date, from date: LocalDate, calendar: Calendar) -> Int {
        let parts = calendar.dateComponents([.hour, .minute, .second], from: instant)
        let days = date.days(until: LocalDate(date: instant, calendar: calendar))
        return days * 86400 + (parts.hour ?? 0) * 3600 + (parts.minute ?? 0) * 60 + (parts.second ?? 0)
    }

    static func rounded(_ seconds: Int) -> Int {
        (seconds + rounding / 2) / rounding * rounding
    }
}

extension TimeEntry {
    /// Compares what the geofence decides (times, break, flags), ignoring id and the owner's note.
    public var withoutIDAndNote: TimeEntry {
        var copy = self
        copy.id = UUID(uuidString: "00000000-0000-0000-0000-000000000000")!
        copy.note = ""
        return copy
    }
}
