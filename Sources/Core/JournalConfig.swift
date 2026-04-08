import Foundation

/// Config structure — mirrors config.toml.
public struct JournalConfig: Sendable {
    public struct ModelConfig: Sendable {
        public var backend: String
        public var ollamaModel: String
        public var ollamaEndpoint: String

        public init(
            backend: String = "ollama",
            ollamaModel: String = "llama3.2:3b",
            ollamaEndpoint: String = "http://localhost:11434"
        ) {
            self.backend = backend
            self.ollamaModel = ollamaModel
            self.ollamaEndpoint = ollamaEndpoint
        }
    }

    public var model: ModelConfig

    public init(model: ModelConfig = ModelConfig()) {
        self.model = model
    }

    /// Loads config from ~/.config/journal/config.toml.
    /// Falls back to defaults if the file is absent or unparseable.
    public static func load() -> JournalConfig {
        // Minimal TOML parser for the two keys we care about.
        let configURL = FileManager.default
            .homeDirectoryForCurrentUser
            .appendingPathComponent(".config/journal/config.toml")
        guard
            let raw = try? String(contentsOf: configURL, encoding: .utf8)
        else { return JournalConfig() }

        var cfg = JournalConfig()
        for line in raw.split(separator: "\n") {
            let parts = line.split(separator: "=", maxSplits: 1).map {
                $0.trimmingCharacters(in: .whitespaces).trimmingCharacters(in: CharacterSet(charactersIn: "\""))
            }
            guard parts.count == 2 else { continue }
            switch parts[0] {
            case "backend": cfg.model.backend = parts[1]
            case "ollama_model": cfg.model.ollamaModel = parts[1]
            case "ollama_endpoint": cfg.model.ollamaEndpoint = parts[1]
            default: break
            }
        }
        return cfg
    }
}
