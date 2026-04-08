import Foundation
import ModelClient

/// Injectable mock for unit tests. Returns configurable canned responses.
public final class MockModelClient: ModelClient, @unchecked Sendable {
    public var redactHandler: ((String) async throws -> RedactionResult)?
    public var tagHandler: ((String, [String]) async throws -> [String])?

    /// Counts how many times each method was called.
    public private(set) var redactCallCount = 0
    public private(set) var tagCallCount = 0

    public init() {}

    public func redact(text: String) async throws -> RedactionResult {
        redactCallCount += 1
        if let handler = redactHandler {
            return try await handler(text)
        }
        // Default: return unchanged text with no substitutions
        return RedactionResult(redactedText: text, substitutions: [], confidence: .high)
    }

    public func tag(entry: String, existingTags: [String]) async throws -> [String] {
        tagCallCount += 1
        if let handler = tagHandler {
            return try await handler(entry, existingTags)
        }
        return []
    }
}
