# How Otsukare calculates

- **Worked** = Σ work entries (end − start − break).
- **Target of a day** = 0 when the day has no entries or an absence entry
  (vacation, sick, child sick, public holiday, special leave), otherwise the
  target frozen on that day.
- **Overtime of a day** = worked − target + manual correction; 0 on credited
  days and while a work entry has no end yet. An overtime-reduction entry keeps
  the day's target, so the day shows −target.
- **Overtime account** = initial balance + Σ overtime of all days.
- **Vacation balance on a date** = starting value + entitlement for every
  1 January after the starting date − vacation days + credits. A half-day
  entry counts 0.5; credits can be whole or half days.
- **24 and 31 December** are ordinary workdays by default. If your employer
  treats them differently, set the rule under *Job → Jahresende* (contract,
  collective agreement or works agreement decides, not Otsukare): *Half day off*
  halves the target of those days and a vacation day taken costs 0.5; *Vacation
  costs half* keeps the target and a vacation day taken costs 0.5. It applies
  only on workdays of the schedule and from the chosen date on; earlier years
  keep their numbers.
- **Public holidays** come from the German state you pick, from Austria (the
  national holidays) or from Switzerland (only the federal 1 August; the rest
  is cantonal). *Own free days* (cantonal holidays, company holidays, bridge
  days) count like public holidays, one-off or every year.

These rules reproduce myTime's own totals for imported data before any credit is
applied.

