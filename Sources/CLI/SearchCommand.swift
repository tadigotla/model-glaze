import ArgumentParser
import Foundation
import Core
import Storage

struct SearchCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "search",
        abstract: "Full-text search over journal entries."
    )

    @Argument(help: "Search query.")
    var query: String

    func run() async throws {
        let config = JournalConfig.load()
        let ctx = try AppContext.make(config: config)
        let entries = try ctx.entries.search(query)
        if entries.isEmpty {
            print("No results for '\(query)'.")
            return
        }
        for entry in entries {
            let date = Date(timeIntervalSince1970: TimeInterval(entry.createdAt))
            let formatted = ISO8601DateFormatter().string(from: date)
            print("\(formatted)  \(entry.id.prefix(8))  \(entry.redactedText.prefix(100))")
        }
    }
}
