import Foundation

/// Checks that look beyond the day itself: rest, travel fatigue, account limits, the 24-week
/// average and free Sundays.
extension CheckContext {
    /// Rest between the last legal-work end of the previous working day (up to two days back) and
    /// the first legal-work start of this day, in absolute time; reported on the later day.
    func restFinding(_ day: WorkDay) -> Finding? {
        let limits = limits(on: day.record.date)
        guard let rest = restBefore(day), rest.seconds < limits.restSeconds else { return nil }
        // Where the law allows a shorter rest now and then, only a rest below that floor is a violation.
        let reduced = limits.reducedRestFloorSeconds.map { rest.seconds >= $0 } == true
        return Finding(code: .restPeriod, severity: reduced ? .hint : nil, date: day.record.date,
                       seconds: rest.seconds, relatedDate: rest.date)
    }

    /// Rest since the last legal-work end of the previous working day (up to two days back); nil
    /// without work, without such a day, or while that day is still running.
    func restBefore(_ day: WorkDay) -> (seconds: Int, date: LocalDate)? {
        guard let start = day.legal.map(\.interval.start).min() else { return nil }
        for back in 1...2 {
            let date = day.record.date.adding(days: -back)
            let previous = workDay(date)
            if previous.isRunning { return nil }
            guard let end = previous.legal.map(\.interval.end).max() else { continue }
            return (max(0, Int(start.timeIntervalSince(end).rounded())), date)
        }
        return nil
    }

    /// A travel block of at least 8 h after which less than 11 h of rest remain before the next
    /// legal-work start on one of the two following days. Rest counts from the end of the travel
    /// day: what follows the travel on the same day (the drive home after landing, a last
    /// appointment) still belongs to it, so the hint is about the night after the trip.
    func travelFatigue(_ day: WorkDay) -> Finding? {
        let date = day.record.date
        let long = day.blocks.filter {
            $0.activity == .travel && Int($0.interval.duration.rounded()) >= ComplianceCheck.longTravelSeconds
        }
        for travel in long {
            let dayEnd = day.blocks.map(\.interval.end).filter { $0 >= travel.interval.end }.max() ?? travel.interval.end
            let next = (1...2).lazy.compactMap { offset -> (LocalDate, Date)? in
                let other = date.adding(days: offset)
                let starts = self.workDay(other).legal.map(\.interval.start).filter { $0 >= dayEnd }
                return starts.min().map { (other, $0) }
            }.first
            guard let (nextDate, start) = next else { continue }
            let gap = Int(start.timeIntervalSince(dayEnd).rounded())
            if gap < limits(on: date).restSeconds {
                return Finding(code: .travelFatigue, date: date, seconds: gap, relatedDate: nextDate)
            }
        }
        return nil
    }

    /// accountUpper / accountLower on the day the running total crosses a configured limit.
    func accountFindings(_ date: LocalDate, rules: ComplianceRules) -> [Finding] {
        guard rules.upperLimitSeconds != nil || rules.lowerLimitSeconds != nil,
              settings.compliance?.governsAccount(date) == true else { return [] }
        let before = accountTotal(through: date.adding(days: -1))
        let after = accountTotal(through: date)
        var result: [Finding] = []
        if let upper = rules.upperLimitSeconds, before < upper, after >= upper {
            result.append(Finding(code: .accountUpper, date: date, seconds: after))
        }
        if let lower = rules.lowerLimitSeconds, before >= lower, after < lower {
            result.append(Finding(code: .accountLower, date: date, seconds: after))
        }
        return result
    }

    /// Legal work of the last 24 weeks (168 days through `date`, Sunday work included) per Werktag
    /// (Mon–Sat, free Saturdays included) without holidays, vacation and sickness. Missing records
    /// are left out of both sides (they are reported as `missingRecord` on their own day).
    /// Reported on working days only when above 8 h: a hint while part of the period is not
    /// documented, a warning once the full period is.
    func averageFinding(_ day: WorkDay) -> Finding? {
        guard limits(on: day.record.date).isGermanSundayRegime, day.legalWork > 0,
              let average = average24Weeks(through: day.record.date),
              average.seconds > ComplianceCheck.longDaySeconds else { return nil }
        return Finding(code: .average24Weeks, severity: average.complete ? .warning : .hint, date: day.record.date,
                       seconds: average.seconds)
    }

    /// The average behind `averageFinding`; `complete` once the whole period is documented, and
    /// how many days of the period are documented.
    func average24Weeks(through date: LocalDate) -> (seconds: Int, complete: Bool, documentedDays: Int)? {
        guard let policy = settings.compliance else { return nil }
        var work = 0
        var werktage = 0.0
        var complete = true
        var documentedDays = 0
        for offset in 0..<168 {
            let other = date.adding(days: -offset)
            guard policy.documents(other) else { complete = false; continue }
            documentedDays += 1
            if isMissingRecord(other) { continue }
            work += workDay(other).legalWork
            guard other.weekday != 1, !isHoliday(other) else { continue }
            let neutral: Set<EntryKind> = [.vacation, .sick, .childSick, .publicHoliday]
            let absent = (days[other]?.entries ?? []).filter { neutral.contains($0.kind) }
                .reduce(0.0) { $0 + ($1.dayFraction ?? 1) }
            werktage += 1 - min(1, absent)
        }
        guard werktage > 0 else { return nil }
        return (Int((Double(work) / werktage).rounded()), complete, documentedDays)
    }

    /// Reported once, on the worked Sunday after which the year can no longer have 15 free Sundays
    /// (Sundays without legal work, unrecorded ones counting as free).
    func freeSundaysFinding(_ day: WorkDay) -> Finding? {
        let date = day.record.date
        guard let free = limits(on: date).freeSundaysPerYear, date.weekday == 1, day.legalWork > 0 else { return nil }
        var sunday = LocalDate(date.year, 1, 1)
        while sunday.weekday != 1 { sunday = sunday.adding(days: 1) }
        var total = 0, worked = 0
        while sunday.year == date.year {
            total += 1
            if sunday <= date && workDay(sunday).legalWork > 0 { worked += 1 }
            sunday = sunday.adding(days: 7)
        }
        return total - worked == free - 1
            ? Finding(code: .freeSundays, date: date) : nil
    }

    /// Reported once per calendar week (Monday to Sunday), on the first day on which the week's legal
    /// work passes the weekly maximum of the rule set; later days of that week stay quiet. Missing
    /// records count as no work.
    func weeklyMaxFinding(_ day: WorkDay) -> Finding? {
        let date = day.record.date
        guard let max = limits(on: date).weeklyMaxSeconds, day.legalWork > 0 else { return nil }
        let monday = date.adding(days: -((date.weekday + 5) % 7))
        var total = 0, before = 0
        for offset in 0...6 {
            let current = monday.adding(days: offset)
            if current > date { break }
            let work = workDay(current).legalWork
            total += work
            if current < date { before += work }
        }
        return total > max && before <= max ? Finding(code: .weeklyMax, date: date, seconds: total) : nil
    }
}
