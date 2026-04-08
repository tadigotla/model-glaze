import Foundation
import Core
import Storage
import Redaction
import ModelClient

/// Shared application context injected into every command.
public struct AppContext: Sendable {
    public let entries: EntryRepository
    public let tags: TagRepository
    public let substitutions: SubstitutionStore
    public let pipeline: RedactionPipeline

    public init(
        entries: EntryRepository,
        tags: TagRepository,
        substitutions: SubstitutionStore,
        pipeline: RedactionPipeline
    ) {
        self.entries = entries
        self.tags = tags
        self.substitutions = substitutions
        self.pipeline = pipeline
    }

    public static func make(config: JournalConfig) throws -> AppContext {
        let pool = try DatabaseMigrator.openDatabase()
        let modelConfig = ModelClientConfig(
            backend: config.model.backend,
            ollamaEndpoint: config.model.ollamaEndpoint,
            ollamaModel: config.model.ollamaModel
        )
        let modelClient = ModelClientFactory.make(config: modelConfig)
        let keyStore = makeKeyStore()
        return AppContext(
            entries: EntryRepository(dbPool: pool),
            tags: TagRepository(dbPool: pool),
            substitutions: SubstitutionStore(keyStore: keyStore),
            pipeline: RedactionPipeline(modelClient: modelClient)
        )
    }

    private static func makeKeyStore() -> any KeyStore {
        #if os(macOS)
        return MacOSKeychainStore()
        #else
        return FileKeyStore()
        #endif
    }
}
