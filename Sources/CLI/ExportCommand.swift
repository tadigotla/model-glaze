import ArgumentParser
import Foundation
import Core
import Storage

struct ExportCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "export",
        abstract: "Export journal entries."
    )

    enum Format: String, ExpressibleByArgument {
        case markdown, json, jsonl
    }

    @Option(name: .long, help: "Output format: markdown, json, jsonl.")
    var format: Format = .markdown

    @Option(name: .long, help: "Include only entries on or after this date (YYYY-MM-DD).")
    var since: String?

    @Option(name: .long, help: "Write output to a file instead of stdout.")
    var output: String?

    func run() async throws {
        let config = JournalConfig.load()
        let ctx = try AppContext.make(config: config)

        var entries = try ctx.entries.fetchAll(limit: 100_000)

        if let sinceStr = since {
            guard let sinceDate = parseDate(sinceStr) else {
                fputs("Error: invalid date '\(sinceStr)'. Use YYYY-MM-DD.\n", stderr)
                throw ExitCode.failure
            }
            entries = entries.filter {
                Date(timeIntervalSince1970: TimeInterval($0.createdAt)) >= sinceDate
            }
        }

        let text: String
        switch format {
        case .markdown: text = formatMarkdown(entries, ctx: ctx)
        case .json:     text = formatJSON(entries, ctx: ctx)
        case .jsonl:    text = formatJSONL(entries, ctx: ctx)
        }

        if let outputPath = output {
            try text.write(toFile: outputPath, atomically: true, encoding: .utf8)
        } else {
            print(text, terminator: "")
        }
    }

    // MARK: - Formatters

    private func formatMarkdown(_ entries: [Entry], ctx: AppContext) -> String {
        entries.map { entry in
            let date = ISO8601DateFormatter().string(from: Date(timeIntervalSince1970: TimeInterval(entry.createdAt)))
            let tags = (try? ctx.tags.fetchTags(forEntryId: entry.id))?.joined(separator: ", ") ?? ""
            var lines = ["## \(date)", "", entry.redactedText]
            if let ctx2 = entry.context { lines.append("_\(ctx2)_") }
            if !tags.isEmpty { lines.append("**Tags:** \(tags)") }
            return lines.joined(separator: "\n")
        }.joined(separator: "\n\n---\n\n")
    }

    private func formatJSON(_ entries: [Entry], ctx: AppContext) -> String {
        let records = entries.map { jsonRecord($0, ctx: ctx) }
        let data = (try? JSONEncoder().encode(records)) ?? Data()
        return String(data: data, encoding: .utf8) ?? "[]"
    }

    private func formatJSONL(_ entries: [Entry], ctx: AppContext) -> String {
        let encoder = JSONEncoder()
        return entries.compactMap { entry -> String? in
            let record = jsonRecord(entry, ctx: ctx)
            guard let data = try? encoder.encode(record) else { return nil }
            return String(data: data, encoding: .utf8)
        }.joined(separator: "\n") + (entries.isEmpty ? "" : "\n")
    }

    private func jsonRecord(_ entry: Entry, ctx: AppContext) -> ExportRecord {
        let date = ISO8601DateFormatter().string(from: Date(timeIntervalSince1970: TimeInterval(entry.createdAt)))
        let tags = (try? ctx.tags.fetchTags(forEntryId: entry.id)) ?? []
        return ExportRecord(
            id: entry.id,
            created_at: date,
            question: entry.redactedText,   // always redacted — never raw
            context: entry.context,
            tags: tags,
            theme: nil,                     // TODO: join from themes table
            confidence: entry.confidence ?? "low",
            source: entry.source
        )
    }

    private func parseDate(_ s: String) -> Date? {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.timeZone = TimeZone(identifier: "UTC")
        return f.date(from: s)
    }
}

// MARK: - Export DTO

struct ExportRecord: Codable {
    let id: String
    let created_at: String
    let question: String
    let context: String?
    let tags: [String]
    let theme: String?
    let confidence: String
    let source: String?
}
