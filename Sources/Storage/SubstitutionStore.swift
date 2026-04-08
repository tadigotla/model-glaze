import Foundation
import ModelClient

/// Encrypts and persists per-entry substitution maps using AES-GCM-256.
/// Key management is delegated to an injected `KeyStore`.
/// No platform conditionals live in this class.
public struct SubstitutionStore: Sendable {
    private let storeURL: URL
    private let keyStore: any KeyStore

    public init(storeURL: URL? = nil, keyStore: any KeyStore) {
        self.storeURL = storeURL ?? SubstitutionStore.defaultStoreURL()
        self.keyStore = keyStore
    }

    // MARK: - Public API

    public func save(entryId: String, substitutions: [Substitution]) throws {
        let key = try resolveKey()
        let plaintext = try JSONEncoder().encode(substitutions)
        let sealedBox = try AES.GCM.seal(plaintext, using: key)
        let blob = sealedBox.combined! // combined includes nonce + ciphertext + tag

        var store = try loadStore()
        store[entryId] = blob
        try saveStore(store)
    }

    public func load(entryId: String) throws -> [Substitution] {
        let key = try resolveKey()
        let store = try loadStore()
        guard let blob = store[entryId] else { return [] }
        let sealedBox = try AES.GCM.SealedBox(combined: blob)
        let plaintext = try AES.GCM.open(sealedBox, using: key)
        return try JSONDecoder().decode([Substitution].self, from: plaintext)
    }

    // MARK: - Helpers

    private func resolveKey() throws -> SymmetricKey {
        if let key = try? keyStore.retrieve() { return key }
        let newKey = SymmetricKey(size: .bits256)
        try keyStore.store(key: newKey)
        return newKey
    }

    /// The store is a JSON dictionary of entryId → base64-encoded blob.
    private func loadStore() throws -> [String: Data] {
        guard FileManager.default.fileExists(atPath: storeURL.path) else { return [:] }
        let data = try Data(contentsOf: storeURL)
        let raw = try JSONDecoder().decode([String: String].self, from: data)
        return raw.compactMapValues { Data(base64Encoded: $0) }
    }

    private func saveStore(_ store: [String: Data]) throws {
        let dir = storeURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let raw = store.mapValues { $0.base64EncodedString() }
        let data = try JSONEncoder().encode(raw)
        try data.write(to: storeURL, options: .atomic)
    }

    static func defaultStoreURL() -> URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".local/share/journal/substitutions.enc")
    }
}
