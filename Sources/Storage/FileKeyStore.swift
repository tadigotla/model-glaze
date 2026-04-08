import Foundation
import ModelClient

/// File-based key store for Linux (and macOS fallback).
/// Stores the symmetric key at ~/.config/journal/.key with permissions 0600.
public struct FileKeyStore: KeyStore {
    private let keyURL: URL

    public init(keyURL: URL? = nil) {
        self.keyURL = keyURL ?? FileKeyStore.defaultKeyURL()
    }

    public func store(key: SymmetricKey) throws {
        let dir = keyURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true, attributes: [
            .posixPermissions: 0o700,
        ])
        let keyData = key.withUnsafeBytes { Data($0) }
        try keyData.write(to: keyURL, options: .atomic)
        try setPermissions(url: keyURL, octal: 0o600)
    }

    public func retrieve() throws -> SymmetricKey {
        try assertPermissions(url: keyURL)
        let data = try Data(contentsOf: keyURL)
        return SymmetricKey(data: data)
    }

    // MARK: - Helpers

    static func defaultKeyURL() -> URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".config/journal/.key")
    }

    private func setPermissions(url: URL, octal: Int) throws {
        try FileManager.default.setAttributes(
            [.posixPermissions: octal],
            ofItemAtPath: url.path
        )
    }

    private func assertPermissions(url: URL) throws {
        let attrs = try FileManager.default.attributesOfItem(atPath: url.path)
        guard let perms = attrs[.posixPermissions] as? Int else { return }
        // Fail if group or world can read
        if perms & 0o077 != 0 {
            throw KeyStoreError.insecurePermissions(url.path)
        }
    }
}

// MARK: - Errors

public enum KeyStoreError: Error, LocalizedError {
    case keyNotFound
    case storageFailed(String)
    case insecurePermissions(String)

    public var errorDescription: String? {
        switch self {
        case .keyNotFound:
            return "Journal encryption key not found. Run 'journal' once to initialise."
        case .storageFailed(let msg):
            return "Failed to store encryption key: \(msg)"
        case .insecurePermissions(let path):
            return """
                Journal key file has insecure permissions. Run:
                  chmod 0600 \(path)
                Then try again.
                """
        }
    }
}
