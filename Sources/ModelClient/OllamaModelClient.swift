import Foundation

/// Model client that calls an Ollama HTTP endpoint.
/// Cross-platform — works on macOS and Linux.
public struct OllamaModelClient: ModelClient {
    private let endpoint: URL
    private let model: String
    private let urlSession: URLSession

    public init(endpoint: URL, model: String, urlSession: URLSession = .shared) {
        self.endpoint = endpoint
        self.model = model
        self.urlSession = urlSession
    }

    public func redact(text: String) async throws -> RedactionResult {
        let systemPrompt = """
            You are a PII redaction assistant. Identify and replace all personally identifiable information.
            Return ONLY a JSON object with fields: redacted_text, substitutions (array of {original, replacement, type}), confidence (high/medium/low).
            """
        let raw = try await generate(system: systemPrompt, prompt: text)
        guard let data = extractJSON(from: raw) else {
            // Fallback: return input unchanged with low confidence
            return RedactionResult(redactedText: text, substitutions: [], confidence: .low)
        }
        let decoded = try JSONDecoder().decode(RedactionResponseDTO.self, from: data)
        return RedactionResult(
            redactedText: decoded.redacted_text,
            substitutions: decoded.substitutions.map {
                Substitution(original: $0.original, replacement: $0.replacement, type: $0.type)
            },
            confidence: RedactionResult.Confidence(rawValue: decoded.confidence) ?? .low
        )
    }

    public func tag(entry: String, existingTags: [String]) async throws -> [String] {
        let tagList = existingTags.prefix(50).joined(separator: ", ")
        let system = "Assign 1–5 topic tags. Prefer existing tags. Return ONLY a JSON array of strings."
        let prompt = "Existing tags: [\(tagList)]\nEntry: \(entry)"
        let raw = try await generate(system: system, prompt: prompt)
        guard let data = extractJSON(from: raw) else { return [] }
        return (try? JSONDecoder().decode([String].self, from: data)) ?? []
    }

    private func generate(system: String, prompt: String) async throws -> String {
        let url = endpoint.appendingPathComponent("api/generate")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let body: [String: Any] = [
            "model": model,
            "system": system,
            "prompt": prompt,
            "stream": false,
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (data, response) = try await urlSession.data(for: request)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw ModelClientError.httpError((response as? HTTPURLResponse)?.statusCode ?? -1)
        }
        let json = try JSONDecoder().decode(OllamaGenerateResponse.self, from: data)
        return json.response
    }
}

private struct OllamaGenerateResponse: Decodable {
    let response: String
}
