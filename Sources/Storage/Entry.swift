import Foundation

/// A journal entry as stored in the database (redacted form only).
public struct Entry: Codable, Identifiable, Sendable {
    public let id: String
    public let createdAt: Int          // Unix timestamp
    public let redactedText: String
    public let context: String?
    public let source: String?
    public let confidence: String?
    public let sessionId: String?

    public init(
        id: String,
        createdAt: Int,
        redactedText: String,
        context: String? = nil,
        source: String? = nil,
        confidence: String? = nil,
        sessionId: String? = nil
    ) {
        self.id = id
        self.createdAt = createdAt
        self.redactedText = redactedText
        self.context = context
        self.source = source
        self.confidence = confidence
        self.sessionId = sessionId
    }
}
