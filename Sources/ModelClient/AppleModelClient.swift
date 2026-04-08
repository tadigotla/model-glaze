#if canImport(FoundationModels)
import Foundation
import FoundationModels

/// Model client backed by Apple's on-device Foundation Model (macOS 26+).
/// This file does not compile on Linux — the `#if canImport(FoundationModels)`
/// guard ensures it is excluded from the Linux build.
public struct AppleModelClient: ModelClient {
    private let session: LanguageModelSession

    public init() {
        self.session = LanguageModelSession()
    }

    public func redact(text: String) async throws -> RedactionResult {
        let prompt = """
            You are a PII redaction assistant. Identify and replace all personally identifiable information in the text below.
            Return a JSON object with exactly these fields:
            {
              "redacted_text": "<text with PII replaced by tokens like [PERSON_1], [ORG_1]>",
              "substitutions": [{"original": "...", "replacement": "...", "type": "name|employer|place|date|other"}],
              "confidence": "high" | "medium" | "low"
            }
            Text: \(text)
            JSON:
            """
        let response = try await session.respond(to: prompt)
        return try parseRedactionResponse(response.content)
    }

    public func tag(entry: String, existingTags: [String]) async throws -> [String] {
        let tagList = existingTags.prefix(50).joined(separator: ", ")
        let prompt = """
            Assign 1–5 topic tags to the journal entry below.
            Prefer existing tags when they fit. Return a JSON array of tag strings only.
            Existing tags: [\(tagList)]
            Entry: \(entry)
            JSON:
            """
        let response = try await session.respond(to: prompt)
        return try parseTagResponse(response.content)
    }
}

private func parseRedactionResponse(_ raw: String) throws -> RedactionResult {
    guard let data = extractJSON(from: raw) else {
        throw ModelClientError.malformedResponse(raw)
    }
    let decoded = try JSONDecoder().decode(RedactionResponseDTO.self, from: data)
    return RedactionResult(
        redactedText: decoded.redacted_text,
        substitutions: decoded.substitutions.map {
            Substitution(original: $0.original, replacement: $0.replacement, type: $0.type)
        },
        confidence: RedactionResult.Confidence(rawValue: decoded.confidence) ?? .low
    )
}

private func parseTagResponse(_ raw: String) throws -> [String] {
    guard let data = extractJSON(from: raw) else {
        throw ModelClientError.malformedResponse(raw)
    }
    return try JSONDecoder().decode([String].self, from: data)
}
#endif
