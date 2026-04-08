import Foundation
import ModelClient

/// Two-pass redaction pipeline: regex first, then model.
public struct RedactionPipeline: Sendable {
    public let modelClient: any ModelClient

    public init(modelClient: any ModelClient) {
        self.modelClient = modelClient
    }

    /// Redacts `text` and returns the final `RedactionResult`.
    /// Raw text never persists beyond this function.
    public func redact(text: String) async throws -> RedactionResult {
        // Pass 1 — deterministic regex
        let (regexRedacted, regexSubs) = RegexRedactor.redact(text: text)

        // Pass 2 — model (contextual PII)
        let modelResult = try await modelClient.redact(text: regexRedacted)

        // Merge substitutions: regex subs first, then model subs
        let mergedSubs = regexSubs + modelResult.substitutions

        return RedactionResult(
            redactedText: modelResult.redactedText,
            substitutions: mergedSubs,
            confidence: modelResult.confidence
        )
    }
}
