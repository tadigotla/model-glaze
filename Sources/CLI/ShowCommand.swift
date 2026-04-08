import ArgumentParser
import Foundation
import Core
import Storage

struct ShowCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "show",
        abstract: "Show a specific journal entry."
    )

    @Argument(help: "Entry ID (or prefix).")
    var id: String

    @Flag(help: "Un-redact the entry using the stored substitution map.")
    var reveal = false

    func run() async throws {
        let config = JournalConfig.load()
        let ctx = try AppContext.make(config: config)

        guard let entry = try ctx.entries.fetchById(id) else {
            fputs("Error: entry '\(id)' not found.\n", stderr)
            throw ExitCode.failure
        }
        let tags = (try? ctx.tags.fetchTags(forEntryId: entry.id)) ?? []
        let date = ISO8601DateFormatter().string(from: Date(timeIntervalSince1970: TimeInterval(entry.createdAt)))

        print("ID:         \(entry.id)")
        print("Date:       \(date)")
        print("Confidence: \(entry.confidence ?? "unknown")")
        print("Source:     \(entry.source ?? "—")")
        print("Tags:       \(tags.isEmpty ? "—" : tags.joined(separator: ", "))")
        if let ctx2 = entry.context { print("Context:    \(ctx2)") }
        print("")

        if reveal {
            let subs = try ctx.substitutions.load(entryId: entry.id)
            var text = entry.redactedText
            for sub in subs { text = text.replacingOccurrences(of: sub.replacement, with: sub.original) }
            print(text)
        } else {
            print(entry.redactedText)
        }
    }
}
