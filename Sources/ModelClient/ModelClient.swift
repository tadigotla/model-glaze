import Foundation

// MARK: - Core types

public struct Substitution: Codable, Sendable {
    public let original: String
    public let replacement: String
    public let type: String

    public init(original: String, replacement: String, type: String) {
        self.original = original
        self.replacement = replacement
        self.type = type
    }
}

public struct RedactionResult: Sendable {
    public let redactedText: String
    public let substitutions: [Substitution]
    public let confidence: Confidence

    public enum Confidence: String, Codable, Sendable {
        case high, medium, low
    }

    public init(redactedText: String, substitutions: [Substitution], confidence: Confidence) {
        self.redactedText = redactedText
        self.substitutions = substitutions
        self.confidence = confidence
    }
}

// MARK: - Protocol

public protocol ModelClient: Sendable {
    func redact(text: String) async throws -> RedactionResult
    func tag(entry: String, existingTags: [String]) async throws -> [String]
}
