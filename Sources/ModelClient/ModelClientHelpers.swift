import Foundation

/// Shared error type for all model client implementations.
public enum ModelClientError: Error, Sendable {
    case malformedResponse(String)
    case httpError(Int)
    case modelUnavailable(String)
}

// MARK: - Shared DTO types

struct RedactionResponseDTO: Decodable {
    let redacted_text: String
    let substitutions: [SubstitutionDTO]
    let confidence: String

    struct SubstitutionDTO: Decodable {
        let original: String
        let replacement: String
        let type: String
    }
}

// MARK: - JSON extraction helper

/// Extracts the first JSON object or array from a raw model response string.
func extractJSON(from raw: String) -> Data? {
    let candidates = [
        findFirst(in: raw, open: "{", close: "}"),
        findFirst(in: raw, open: "[", close: "]"),
    ]
    for candidate in candidates.compactMap({ $0 }) {
        if let data = candidate.data(using: .utf8),
           (try? JSONSerialization.jsonObject(with: data)) != nil {
            return data
        }
    }
    return nil
}

private func findFirst(in string: String, open: Character, close: Character) -> String? {
    guard let start = string.firstIndex(of: open) else { return nil }
    var depth = 0
    var end = start
    for idx in string[start...].indices {
        let ch = string[idx]
        if ch == open { depth += 1 }
        if ch == close {
            depth -= 1
            if depth == 0 {
                end = idx
                break
            }
        }
    }
    guard depth == 0 else { return nil }
    return String(string[start...end])
}
