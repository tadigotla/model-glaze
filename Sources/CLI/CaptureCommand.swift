import ArgumentParser
import Foundation
import Core
import Storage

struct CaptureCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "capture",
        abstract: "Capture a new journal entry."
    )

    @Argument(help: "The question or thought to capture.")
    var text: String

    @Option(name: .long, help: "Optional context note.")
    var context: String?

    @Option(name: .long, help: "Source tag (e.g. reading, meeting, shower).")
    var source: String?

    func run() async throws {
        let config = JournalConfig.load()
        let ctx = try AppContext.make(config: config)

        let result = try await ctx.pipeline.redact(text: text)
        let entry = Entry(
            id: generateID(),
            createdAt: Int(Date().timeIntervalSince1970),
            redactedText: result.redactedText,
            context: context,
            source: source,
            confidence: result.confidence.rawValue
        )
        try ctx.entries.insert(entry)
        if !result.substitutions.isEmpty {
            try ctx.substitutions.save(entryId: entry.id, substitutions: result.substitutions)
        }
        // Tag the entry
        let existingTags = (try? ctx.tags.fetchAllTags()) ?? []
        let newTags = try await ctx.pipeline.modelClient.tag(
            entry: result.redactedText,
            existingTags: existingTags
        )
        if !newTags.isEmpty {
            try ctx.tags.insert(entryId: entry.id, tags: newTags)
        }
        print("Captured: \(entry.id)")
        if !newTags.isEmpty { print("Tags: \(newTags.joined(separator: ", "))") }
    }
}

private func generateID() -> String {
    UUID().uuidString.lowercased().replacingOccurrences(of: "-", with: "")
}
