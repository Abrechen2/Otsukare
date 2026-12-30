import Foundation
import OtsukareCore

extension RuleSet {
    var title: String {
        switch self {
        case .germany: return String(localized: "Deutschland")
        case .austria: return String(localized: "Österreich")
        case .switzerland: return String(localized: "Schweiz")
        }
    }

    /// "geprüft nach …" on the finding about work abroad.
    var lawName: String {
        switch self {
        case .germany: return String(localized: "deutschem Recht")
        case .austria: return String(localized: "österreichischem Recht")
        case .switzerland: return String(localized: "Schweizer Recht")
        }
    }

    /// The two fixed lines of "Gesetzliche Grenzen" in the rules.
    var limitLines: (String, String) {
        switch self {
        case .germany:
            return (String(localized: "10 h · Pausen 30/45 min · 11 h Ruhe · 15 freie Sonntage"),
                    String(localized: "Ersatzruhetag binnen 2 bzw. 8 Wochen inkl. Einsatztag"))
        case .austria:
            return (String(localized: "12 h am Tag · 60 h pro Woche · Pause 30 min · 11 h Ruhe"),
                    String(localized: "Sonntags- und Feiertagsruhe werden nicht geprüft"))
        case .switzerland:
            return (String(localized: "Woche 45/50 h · Pausen 15/30/60 min · 11 h Ruhe"),
                    String(localized: "Sonntagsarbeit und Ersatzruhe werden nicht geprüft"))
        }
    }

    /// The legal basis and what is not checked, with the date the law was last read.
    var noticeText: String {
        switch self {
        case .germany:
            return String(localized: "Die Prüfungen folgen dem deutschen Arbeitszeitgesetz (ArbZG), Stand Dezember 2026. Sie sind Hinweise und keine Rechtsberatung. Für spätere Gesetzesänderungen wird keine Gewähr übernommen.")
        case .austria:
            return String(localized: "Die Prüfungen folgen dem österreichischen Arbeitszeitgesetz (AZG), Stand Dezember 2026: Höchstgrenzen, Ruhepause und tägliche Ruhezeit. Nicht geprüft werden Wochenend- und Feiertagsruhe (ARG), Durchrechnungszeiträume und Ausnahmen durch Kollektivvertrag oder Betriebsvereinbarung. Sie sind Hinweise und keine Rechtsberatung. Für spätere Gesetzesänderungen wird keine Gewähr übernommen.")
        case .switzerland:
            return String(localized: "Die Prüfungen folgen dem Schweizer Arbeitsgesetz (ArG), Stand Dezember 2026: wöchentliche Höchstarbeitszeit, Pausen und tägliche Ruhezeit. Nicht geprüft werden die Tagesspanne, Sonntags- und Nachtarbeit, Überzeit und Bewilligungen. Das Gesetz gilt nicht für alle Arbeitnehmer, zum Beispiel nicht für leitende Angestellte. Sie sind Hinweise und keine Rechtsberatung. Für spätere Gesetzesänderungen wird keine Gewähr übernommen.")
        }
    }
}
