import ArgumentParser
import Foundation
import Core
import Storage

struct ListCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "list",
        abstract: "List recent journal entries."
    )

    @Flag(help: "Show only today's entries.")
    var today = false

    @Flag(help: "Show entries from the past week.")
    var week = false

    @Option(name: .long, help: "Filter by tag.")
    var tag: String?

    func run() async throws {
        let config = JournalConfig.load()
        let ctx = try AppContext.make(config: config)

        let entries: [Entry]
        if let tag {
            entries = try ctx.entries.fetchByTag(tag)
        } else if today {
            let midnight = Calendar.current.startOfDay(for: Date())
            entries = try ctx.entries.fetchByDateRange(from: midnight, to: Date())
        } else if week {
            let weekAgo = Calendar.current.date(byAdding: .day, value: -7, to: Date())!
            entries = try ctx.entries.fetchByDateRange(from: weekAgo, to: Date())
        } else {
            entries = try ctx.entries.fetchAll(limit: 50)
        }

        if entries.isEmpty {
            print("No entries found.")
            return
        }
        for entry in entries {
            let date = Date(timeIntervalSince1970: TimeInterval(entry.createdAt))
            let formatted = ISO8601DateFormatter().string(from: date)
            let tags = (try? ctx.tags.fetchTags(forEntryId: entry.id)) ?? []
            let tagsStr = tags.isEmpty ? "" : "  [\(tags.joined(separator: ", "))]"
            print("\(formatted)  \(entry.id.prefix(8))  \(entry.redactedText.prefix(80))\(tagsStr)")
        }
    }
}
