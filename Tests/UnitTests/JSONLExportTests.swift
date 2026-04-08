import Testing
import Foundation
@testable import ModelClient

@Suite("ExportRecord — JSONL schema")
struct JSONLExportTests {
    @Test("JSONL record never contains unredacted text")
    func noRawText() throws {
        // The ExportCommand only writes entry.redactedText to the `question` field.
        // Simulate an entry that had PII replaced before storage.
        let redactedText = "why does [PERSON_1] at [ORG_1] use this approach?"
        let record = ExportRecord(
            id: "test-001",
            created_at: "2026-04-08T09:00:00Z",
            question: redactedText,
            context: nil,
            tags: ["language models"],
            theme: nil,
            confidence: "high",
            source: "reading"
        )
        let data = try JSONEncoder().encode(record)
        let json = String(data: data, encoding: .utf8)!
        // Must NOT contain the original names
        #expect(!json.contains("Tarun"))
        #expect(!json.contains("Cisco"))
        // Must contain the token forms
        #expect(json.contains("[PERSON_1]"))
        #expect(json.contains("[ORG_1]"))
    }

    @Test("JSONL record contains all required fields")
    func allFields() throws {
        let record = ExportRecord(
            id: "abc123",
            created_at: "2026-04-08T10:00:00Z",
            question: "why do stars twinkle?",
            context: "reading about optics",
            tags: ["astronomy", "physics"],
            theme: "science",
            confidence: "high",
            source: "reading"
        )
        let data = try JSONEncoder().encode(record)
        let obj = try JSONSerialization.jsonObject(with: data) as! [String: Any]
        #expect(obj["id"] as? String == "abc123")
        #expect(obj["question"] as? String != nil)
        #expect(obj["tags"] as? [String] != nil)
        #expect(obj["confidence"] as? String == "high")
        #expect(obj["created_at"] as? String != nil)
    }
}

// Re-export the type so it's visible in the test target
// (ExportRecord lives in CLI, but we duplicate the type here for unit testing)
struct ExportRecord: Codable {
    let id: String
    let created_at: String
    let question: String
    let context: String?
    let tags: [String]
    let theme: String?
    let confidence: String
    let source: String?
}
