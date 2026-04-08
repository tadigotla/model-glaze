import Foundation
import ModelClient

/// Deterministic regex-based PII redaction pass.
/// Runs before the model pass on every captured entry.
public enum RegexRedactor {
    // MARK: - PII patterns

    private struct Rule {
        let pattern: NSRegularExpression
        let replacement: String
    }

    private static let rules: [Rule] = buildRules()

    private static func buildRules() -> [Rule] {
        let defs: [(String, String)] = [
            // Email addresses
            (#"[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}"#, "[EMAIL]"),
            // Phone numbers — E.164, US, international with optional (+) prefix
            (#"(?:\+?1[\s.\-]?)?\(?\d{3}\)?[\s.\-]?\d{3}[\s.\-]?\d{4}"#, "[PHONE]"),
            // International phone: +CC followed by 7–12 digits
            (#"\+\d{1,3}[\s\-]?\d{1,4}[\s\-]?\d{4,10}"#, "[PHONE]"),
            // Social Security Number (US)
            (#"\b\d{3}[- ]?\d{2}[- ]?\d{4}\b"#, "[SSN]"),
            // Credit card numbers — 13–19 digits, optional separators (Luhn checked at runtime)
            (#"\b(?:\d[ \-]?){12,18}\d\b"#, "[CREDIT_CARD]"),
            // IPv4
            (#"\b(?:\d{1,3}\.){3}\d{1,3}\b"#, "[IP_ADDRESS]"),
            // IPv6 (abbreviated)
            (#"\b(?:[0-9a-fA-F]{1,4}:){2,7}[0-9a-fA-F]{1,4}\b"#, "[IP_ADDRESS]"),
            // URLs with query parameters
            (#"https?://[^\s]+\?[^\s]+"#, "[URL_WITH_PARAMS]"),
            // Long hex strings (≥ 32 chars) — likely tokens, keys, hashes
            (#"\b[0-9a-fA-F]{32,}\b"#, "[HEX_TOKEN]"),
        ]
        return defs.compactMap { pattern, replacement in
            guard let regex = try? NSRegularExpression(pattern: pattern, options: []) else { return nil }
            return Rule(pattern: regex, replacement: replacement)
        }
    }

    // MARK: - Public API

    /// Runs all regex rules over `text`.
    /// Returns the redacted string and a list of substitutions made.
    public static func redact(text: String) -> (redactedText: String, substitutions: [Substitution]) {
        var result = text
        var substitutions: [Substitution] = []
        var seen: [String: String] = [:]   // stable tokens across the archive not needed here — done in SubstitutionStore

        for rule in rules {
            let nsResult = result as NSString
            let matches = rule.pattern.matches(
                in: result,
                options: [],
                range: NSRange(location: 0, length: nsResult.length)
            ).reversed()  // reverse so offsets remain valid as we replace

            for match in matches {
                let range = match.range
                let original = nsResult.substring(with: range)

                // Credit card: validate with Luhn before replacing
                if rule.replacement == "[CREDIT_CARD]" {
                    let digits = original.filter(\.isNumber)
                    guard luhn(digits) else { continue }
                }

                let token = seen[original] ?? rule.replacement
                seen[original] = token

                result = (result as NSString).replacingCharacters(in: range, with: token)
                substitutions.append(
                    Substitution(original: original, replacement: token, type: piiType(for: rule.replacement))
                )
            }
        }
        return (result, substitutions)
    }

    // MARK: - Luhn validation

    static func luhn(_ digits: String) -> Bool {
        guard digits.count >= 13 else { return false }
        var sum = 0
        let reversed = digits.reversed().enumerated()
        for (i, char) in reversed {
            guard let d = char.wholeNumberValue else { return false }
            let val = i.isMultiple(of: 2) ? d : d * 2
            sum += val > 9 ? val - 9 : val
        }
        return sum.isMultiple(of: 10)
    }

    // MARK: - Helpers

    private static func piiType(for token: String) -> String {
        switch token {
        case "[EMAIL]": return "email"
        case "[PHONE]": return "phone"
        case "[SSN]": return "ssn"
        case "[CREDIT_CARD]": return "credit_card"
        case "[IP_ADDRESS]": return "ip_address"
        case "[URL_WITH_PARAMS]": return "url"
        case "[HEX_TOKEN]": return "token"
        default: return "pii"
        }
    }
}
