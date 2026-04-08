import Foundation
import ModelClient

/// Abstracts key storage behind a platform-independent interface.
public protocol KeyStore: Sendable {
    func store(key: SymmetricKey) throws
    func retrieve() throws -> SymmetricKey
}
