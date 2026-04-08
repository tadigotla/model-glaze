import ArgumentParser
import Foundation
import Core
import Storage

struct TimelineCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "timeline",
        abstract: "Month-by-month curiosity map."
    )

    func run() async throws {
        let config = JournalConfig.load()
        let ctx = try AppContext.make(config: config)
        let entries = try ctx.entries.fetchAll(limit: 10_000)

        var byMonth: [String: Int] = [:]
        let cal = Calendar.current
        for entry in entries {
            let date = Date(timeIntervalSince1970: TimeInterval(entry.createdAt))
            let comps = cal.dateComponents([.year, .month], from: date)
            let key = String(format: "%04d-%02d", comps.year!, comps.month!)
            byMonth[key, default: 0] += 1
        }

        print("Month       Entries")
        print("─────────── ───────")
        for key in byMonth.keys.sorted() {
            let count = byMonth[key]!
            let bar = String(repeating: "█", count: min(count, 40))
            print("\(key)  \(String(format: "%3d", count))  \(bar)")
        }
    }
}
