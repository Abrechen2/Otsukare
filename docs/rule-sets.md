# Rule sets: Germany, Austria, Switzerland

The documentation mode checks days against one rule set. Germany (ArbZG) is the default. Austria (AZG) and
Switzerland (ArG) are chosen in *Mehr → Nachweis → Regeln → Regelsatz* and apply from the day of the change as a
new rule version, so older months keep the rule set they were checked with. Statements, CSV and PDF name the law
that was used. A backup with a non-German rule set is stored as format version 3 (older apps refuse it).

## What is checked

| | Germany (ArbZG) | Austria (AZG) | Switzerland (ArG) |
|---|---|---|---|
| Daily maximum | 10 h (§ 3) | 12 h (§ 9 Abs. 1) | none (see not checked) |
| Weekly maximum | average rule | 60 h (§ 9 Abs. 1) | 45 h or 50 h, your choice (Art. 9) |
| Breaks | 30 min over 6 h, 45 min over 9 h, parts of 15 min (§ 4) | 30 min over 6 h, parts of 10 min (§ 11) | 15 min over 5.5 h, 30 min over 7 h, 60 min over 9 h (Art. 15) |
| Daily rest | 11 h (§ 5) | 11 h (§ 12) | 11 h; 8 h shows as a hint (once a week allowed, Art. 15a) |
| Sunday and holiday rest | checked (§§ 9, 11) | not checked | not checked |

## Not checked for Austria and Switzerland

Sunday and holiday rest and replacement rest (ARG; ArG Art. 18 to 20a), the 17-week average of the AZG, the Swiss
14-hour span, night and overtime rules, collective or works agreements, and groups the law does not cover
(for example senior managers). The in-app notice says so. The automatic break placement and the presets still
use the German stages (they satisfy the Austrian rule; the Swiss 15 min at 5.5 h and 60 min at 9 h are not
produced automatically).

## Sources and as-of dates

- AZG: RIS (ris.bka.gv.at), version of 30 December 2026: §§ 3, 9, 11, 12.
- ArG, SR 822.11: Fedlex, text "Stand am 1. September 2023": Art. 9, 10, 15, 15a, 17a, 18 to 20a. The ordinance
  ArGV 1 was not read.
- The limits live in `Compliance/RuleSet.swift` (`LegalLimits`); tests in `RuleSetTests.swift`.
- Law changes need an app update; there is no server to push them.
