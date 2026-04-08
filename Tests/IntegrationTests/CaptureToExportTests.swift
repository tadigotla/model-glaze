import Testing
import Foundation
import GRDB
@testable import Storage
@testable import ModelClient
@testable import Redaction
@testable import Core

@Suite("Integration: capture → list → search → export flow")
struct CaptureToExportTests {
    /// Spin up an in-memory DB + RegexOnlyClient (no Ollama needed).
    func makeContext() throws -> (entries: EntryRepository, tags: TagRepository, subs: SubstitutionStore) {
        let tmpDB = FileManager.default.temporaryDirectory
            .appendingPathComponent("journal-test-\(UUID().uuidString).db")
        let pool = try DatabasePool(path: tmpDB.path)
        try DatabaseMigrator.migrate(pool)
        let keyStore = InMemoryKeyStoreForIntegration()
        let tmpSubs = FileManager.default.temporaryDirectory.appendingPathComponent("subs-\(UUID().uuidString).enc")
        return (
            entries: EntryRepository(dbPool: pool),
            tags: TagRepository(dbPool: pool),
            subs: SubstitutionStore(storeURL: tmpSubs, keyStore: keyStore)
        )
    }

    @Test("full flow: insert → fetchAll → search → FTS returns result")
    func captureToSearch() throws {
        let (entries, tags, _) = try makeContext()

        let entry = Entry(
            id: "int-001",
            createdAt: Int(Date().timeIntervalSince1970),
            redactedText: "why is quantum entanglement so surprising?",
            context: nil,
            source: "reading",
            confidence: "high"
        )
        try entries.insert(entry)
        try tags.insert(entryId: entry.id, tags: ["physics", "qm"])

        let all = try entries.fetchAll(limit: 10)
        #expect(all.count == 1)
        #expect(all.first?.id == "int-001")

        let hits = try entries.search("entanglement")
        #expect(!hits.isEmpty)
        #expect(hits.first?.id == "int-001")
    }

    @Test("fetchByTag returns only tagged entries")
    func fetchByTag() throws {
        let (entries, tags, _) = try makeContext()

        let e1 = Entry(id: "t-001", createdAt: 1, redactedText: "question one", context: nil, source: nil, confidence: nil)
        let e2 = Entry(id: "t-002", createdAt: 2, redactedText: "question two", context: nil, source: nil, confidence: nil)
        try entries.insert(e1)
        try entries.insert(e2)
        try tags.insert(entryId: e1.id, tags: ["physics"])
        try tags.insert(entryId: e2.id, tags: ["biology"])

        let physics = try entries.fetchByTag("physics")
        #expect(physics.count == 1)
        #expect(physics.first?.id == "t-001")
    }

    @Test("fetchByDateRange scopes correctly")
    func fetchByDateRange() throws {
        let (entries, _, _) = try makeContext()
        let now = Date()
        let e1 = Entry(id: "d-001", createdAt: Int(now.timeIntervalSince1970 - 3600), redactedText: "old", context: nil, source: nil, confidence: nil)
        let e2 = Entry(id: "d-002", createdAt: Int(now.timeIntervalSince1970), redactedText: "new", context: nil, source: nil, confidence: nil)
        try entries.insert(e1)
        try entries.insert(e2)

        let since = now.addingTimeInterval(-1800)
        let results = try entries.fetchByDateRange(from: since, to: now.addingTimeInterval(60))
        #expect(results.count == 1)
        #expect(results.first?.id == "d-002")
    }
}

// MARK: - Test helpers

final class InMemoryKeyStoreForIntegration: KeyStore {
    nonisolated(unsafe) private var stored: SymmetricKey?
    func store(key: SymmetricKey) throws { stored = key }
    func retrieve() throws -> SymmetricKey {
        guard let k = stored else { throw KeyStoreError.keyNotFound }
        return k
    }
}
