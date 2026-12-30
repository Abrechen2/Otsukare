# Working-time documentation (ArbZG mode)

Other countries: see [rule-sets.md](rule-sets.md).

An optional mode for people whose employer asks for a monthly working-time
record under the German Working Time Act (*Arbeitszeitgesetz*, ArbZG). It is
**off by default**; as long as it is off, Otsukare behaves as it does without it.
Switch it on in the settings (section "Arbeitszeitnachweis", switch "Nachweis nach ArbZG").

**Versioned rules.** Switching on, switching off and changing a rule only
start or end a rule version **from today**. A day is judged by the version
that covers it, so days before the start keep the old rules and nothing in
the past is recalculated. The overtime account follows the mode from its
account-rules date, with an opening balance that you confirm after checking it.

### Fixed checks and agreement settings

Statutory limits are fixed and cannot be changed:

- at most 10 hours of work per day
- breaks of 30 minutes (more than 6 h) or 45 minutes (more than 9 h), in parts
  of at least 15 minutes, and no more than 6 hours without a break
- 11 hours of rest between two working days
- work on a Sunday or public holiday needs a replacement rest day within 2
  weeks (Sunday) or 8 weeks (holiday), counting the work day; the deadline
  moves back to the previous working day that is not a holiday
- 15 Sundays per year free of work
- an average of at most 8 hours per working day over 24 weeks (shown as a hint
  while the reference period is incomplete)

Everything that depends on the agreement with the employer is a setting with a
neutral default: how passive travel counts (1:1, capped per day, reduced or not at
all), whether business meals count towards the account (they are always
working time under the ArbZG), a minimum credit for work on weekends and
holidays, a surcharge, whether a replacement rest day reduces the account by
the daily target, upper and lower account limits, whether Otsukare asks about
travel, an automatic break, the location span, how long visits are kept, the
reminder day, the recipient, signature fields and archiving. Defaults: travel
1:1, no minimum credit, no surcharge, no limits, no automatic break.

### Entering times

- **Stamping card** on the first screen: "Kommen" / "Gehen" with a running
  timer.
- **Automatic break**: if a stamped day ends without a break, Otsukare can insert
  the statutory one. It counts immediately but stays marked unconfirmed until
  you confirm it.
- **Location stamping**: the stay at the office location can span first
  arrival to last departure or become one block per stay. Minutes are exact (no
  rounding). Gaps between stays are inferred as work and Otsukare asks whether a
  gap was a break; these values also stay unconfirmed until you confirm them.
- **Timeline editor** for a day with blocks for work, breaks, passive travel
  and business meals, with time zones for trips abroad.
- **Travel prompt**: when a trip needs a decision, Otsukare asks whether the
  journey was working time; the setting controls how often.
- **Findings never block saving.** Violations stay visible. You can attach a
  reason, mark a case as an emergency or exceptional case under § 14 ArbZG and
  record the date the employer was informed. This never hides the finding.
- Open replacement-rest obligations are listed with their deadlines and
  reminders; booking a replacement rest day fulfils them.

### Monthly statement

*Monatsabschluss* builds a statement per month: a PDF (one row per day with
times, breaks, work, travel, check result and a summary, optionally with
signature fields) and a CSV, both listing working times and the place names of your entries. Every creation is a
new version. Days changed after a version was created appear as corrections
(old → new) in the next version; a change in an earlier month invalidates a
later confirmation. You can mark a version as sent and as confirmed by the
employer. A reminder points to the monthly close on the configured day.

If archiving is on, each version is stored permanently in the folder
`Nachweise/` inside the automatic backup folder.

### Responsibilities and limits

- The **employer** stays responsible for receiving the records, checking them
  and keeping them for at least two years (§ 16 ArbZG). Otsukare only produces the
  statement.
- Rules of the statutory minimum wage for working-time accounts (§ 2 MiLoG)
  are **not** checked by the app.
- Otsukare is not legal advice. The default settings are not an agreement; set
  them as agreed with your employer.
- The checks follow the **German** Working Time Act as of December 2026. They
  are hints; no warranty is given for later changes in the law. Rules for other
  countries (Austria, Switzerland) are not built in yet.

### Privacy

All data stays on the device and in your own iCloud Drive folder. Raw location
visits are deleted after the retention period you set;
afterwards only the working times derived from them remain. Statements contain
working times and place names, never coordinates or raw location data.

