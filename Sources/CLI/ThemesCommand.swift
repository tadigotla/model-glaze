import ArgumentParser
import Foundation
import Core
import Storage

struct ThemesCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "themes",
        abstract: "Show or recompute curiosity themes across the archive."
    )

    @Flag(help: "Force recomputation of all themes.")
    var recompute = false

    func run() async throws {
        let config = JournalConfig.load()
        let ctx = try AppContext.make(config: config)

        let themesURL = DatabaseMigrator.dataDirectory().appendingPathComponent("themes.json")

        if !recompute, let cached = loadCachedThemes(from: themesURL) {
            printThemes(cached)
            return
        }

        print("Recomputing themes…")
        let entries = try ctx.entries.fetchAll(limit: 500)
        guard !entries.isEmpty else { print("No entries yet."); return }

        // Build batches of ≤ 4096 chars
        let batchSize = 4096
        var batches: [[Entry]] = []
        var current: [Entry] = []
        var currentLen = 0
        for entry in entries {
            let len = entry.redactedText.count
            if currentLen + len > batchSize, !current.isEmpty {
                batches.append(current)
                current = [entry]
                currentLen = len
            } else {
                current.append(entry)
                currentLen += len
            }
        }
        if !current.isEmpty { batches.append(current) }

        var batchSummaries: [String] = []
        for batch in batches {
            let combined = batch.map(\.redactedText).joined(separator: "\n---\n")
            let summary = try await ctx.pipeline.modelClient.tag(
                entry: combined,
                existingTags: []
            ).joined(separator: ", ")
            batchSummaries.append(summary)
        }

        // Final reduce
        let finalThemes = try await ctx.pipeline.modelClient.tag(
            entry: batchSummaries.joined(separator: "\n"),
            existingTags: []
        )
        try saveCachedThemes(finalThemes, to: themesURL)
        printThemes(finalThemes)
    }

    private func printThemes(_ themes: [String]) {
        print("Themes:")
        for (i, theme) in themes.enumerated() { print("  \(i + 1). \(theme)") }
    }

    private func loadCachedThemes(from url: URL) -> [String]? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode([String].self, from: data)
    }

    private func saveCachedThemes(_ themes: [String], to url: URL) throws {
        let data = try JSONEncoder().encode(themes)
        try data.write(to: url, options: .atomic)
    }
}
