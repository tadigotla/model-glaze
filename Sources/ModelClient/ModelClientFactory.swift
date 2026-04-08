import Foundation

/// Parameters extracted from config.toml that `ModelClientFactory` needs.
/// Defined here so `ModelClient` target stays independent of `Core`.
public struct ModelClientConfig: Sendable {
    public let backend: String
    public let ollamaEndpoint: String
    public let ollamaModel: String

    public init(backend: String, ollamaEndpoint: String, ollamaModel: String) {
        self.backend = backend
        self.ollamaEndpoint = ollamaEndpoint
        self.ollamaModel = ollamaModel
    }
}

/// Instantiates the appropriate `ModelClient` for the current platform.
public enum ModelClientFactory {
    public static func make(config: ModelClientConfig) -> any ModelClient {
        #if canImport(FoundationModels)
        if config.backend == "apple" {
            return AppleModelClient()
        }
        #endif
        if config.backend == "ollama" || isLinux() {
            guard let endpoint = URL(string: config.ollamaEndpoint) else {
                warnFallback()
                return RegexOnlyClient()
            }
            return OllamaModelClient(endpoint: endpoint, model: config.ollamaModel)
        }
        warnFallback()
        return RegexOnlyClient()
    }

    private static func isLinux() -> Bool {
        #if os(Linux)
        return true
        #else
        return false
        #endif
    }

    nonisolated(unsafe) private static var hasWarnedFallback = false
    private static func warnFallback() {
        guard !hasWarnedFallback else { return }
        hasWarnedFallback = true
        fputs(
            "warning: No model backend available. Using regex-only redaction; tagging disabled.\n",
            stderr
        )
    }
}
