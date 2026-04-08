import Testing
import Foundation
@testable import Storage
@testable import ModelClient

/// An in-memory KeyStore for tests — never touches Keychain or disk.
final class InMemoryKeyStore: KeyStore {
    nonisolated(unsafe) private var stored: SymmetricKey?

    func store(key: SymmetricKey) throws { stored = key }
    func retrieve() throws -> SymmetricKey {
        guard let key = stored else { throw KeyStoreError.keyNotFound }
        return key
    }
}

@Suite("SubstitutionStore")
struct SubstitutionStoreTests {
    @Test("round-trip encode and decrypt preserves all entries")
    func roundTrip() throws {
        let tmpURL = FileManager.default.temporaryDirectory.appendingPathComponent(
            "test-subs-\(UUID().uuidString).enc"
        )
        defer { try? FileManager.default.removeItem(at: tmpURL) }

        let keyStore = InMemoryKeyStore()
        let store = SubstitutionStore(storeURL: tmpURL, keyStore: keyStore)

        let subs = (1...10).map { i in
            Substitution(original: "Name\(i)", replacement: "[PERSON_\(i)]", type: "name")
        }
        try store.save(entryId: "entry-001", substitutions: subs)
        let loaded = try store.load(entryId: "entry-001")

        #expect(loaded.count == 10)
        for (original, loaded) in zip(subs, loaded) {
            #expect(original.original == loaded.original)
            #expect(original.replacement == loaded.replacement)
        }
    }

    @Test("missing entry returns empty array")
    func missingEntry() throws {
        let tmpURL = FileManager.default.temporaryDirectory.appendingPathComponent(
            "test-subs-\(UUID().uuidString).enc"
        )
        defer { try? FileManager.default.removeItem(at: tmpURL) }

        let store = SubstitutionStore(storeURL: tmpURL, keyStore: InMemoryKeyStore())
        let result = try store.load(entryId: "nonexistent")
        #expect(result.isEmpty)
    }

    @Test("existing key is reused across SubstitutionStore instances")
    func keyReuse() throws {
        let tmpURL = FileManager.default.temporaryDirectory.appendingPathComponent(
            "test-subs-\(UUID().uuidString).enc"
        )
        defer { try? FileManager.default.removeItem(at: tmpURL) }

        let sharedKeyStore = InMemoryKeyStore()

        let store1 = SubstitutionStore(storeURL: tmpURL, keyStore: sharedKeyStore)
        let subs = [Substitution(original: "Alice", replacement: "[PERSON_1]", type: "name")]
        try store1.save(entryId: "e1", substitutions: subs)

        // New instance, same keyStore — should decrypt successfully
        let store2 = SubstitutionStore(storeURL: tmpURL, keyStore: sharedKeyStore)
        let loaded = try store2.load(entryId: "e1")
        #expect(loaded.first?.original == "Alice")
    }
}
