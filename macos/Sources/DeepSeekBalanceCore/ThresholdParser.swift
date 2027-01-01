import Foundation

/// Parses the alert amount typed by the user.
///
/// Accepts `.` or `,` as the decimal separator, so both `10.50` and `10,50` mean ten dollars fifty.
/// An optional leading `$` and surrounding whitespace are ignored. When both separators appear,
/// the last one is taken as the decimal separator and the other as a grouping separator
/// (`1,234.56` and `1.234,56` both parse as 1234.56). Negative values and anything that is not
/// a plain non-negative decimal are rejected.
public enum ThresholdParser {
    public static func parse(_ text: String) -> Decimal? {
        var trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.hasPrefix("$") {
            trimmed = String(trimmed.dropFirst()).trimmingCharacters(in: .whitespaces)
        }
        guard !trimmed.isEmpty else { return nil }

        let lastDot = trimmed.lastIndex(of: ".")
        let lastComma = trimmed.lastIndex(of: ",")
        let normalized: String
        switch (lastDot, lastComma) {
        case (_, nil):
            // No comma: a dot (or nothing) is the decimal separator.
            normalized = trimmed
        case (nil, _):
            // Only commas: the comma is the decimal separator.
            normalized = trimmed.replacingOccurrences(of: ",", with: ".")
        case let (dot?, comma?):
            if dot > comma {
                // 1,234.56 — dots are decimal, commas are grouping.
                normalized = trimmed.replacingOccurrences(of: ",", with: "")
            } else {
                // 1.234,56 — commas are decimal, dots are grouping.
                normalized = trimmed.replacingOccurrences(of: ".", with: "").replacingOccurrences(of: ",", with: ".")
            }
        }

        let allowed = CharacterSet(charactersIn: "0123456789.")
        guard normalized.rangeOfCharacter(from: allowed.inverted) == nil,
              normalized.filter({ $0 == "." }).count <= 1,
              normalized.contains(where: { $0.isNumber }) else {
            return nil
        }
        guard let value = Decimal(string: normalized, locale: Locale(identifier: "en_US_POSIX")), value >= 0 else {
            return nil
        }
        return value
    }
}
