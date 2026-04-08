import Foundation

/// Fallback client used when no AI backend is configured or reachable.
/// Regex redaction is handled by `RedactionPipeline` *before* the model pass,
/// so all obvious PII is already replaced by the time this is called.
/// This client returns the text as-is with no additional substitutions.
public struct RegexOnlyClient: ModelClient {
    public init() {}

    public func redact(text: String) async throws -> RedactionResult {
        RedactionResult(redactedText: text, substitutions: [], confidence: .low)
    }

    public func tag(entry: String, existingTags: [String]) async throws -> [String] {
        []
    }
}
