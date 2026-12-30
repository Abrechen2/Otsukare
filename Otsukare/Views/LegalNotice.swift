import Foundation
import OtsukareCore

/// The legal basis of the checks, shown wherever the ArbZG mode is explained or its result is read.
/// Update the date when the checks are reviewed against the law again.
enum LegalNotice {
    static var text: String { text(for: .germany) }

    static func text(for ruleSet: RuleSet) -> String { ruleSet.noticeText }
}
