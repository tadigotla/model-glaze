import ArgumentParser
import Foundation
import Core

@main
struct JournalCLI: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "journal",
        abstract: "A local-first curiosity journal.",
        subcommands: [
            CaptureCommand.self,
            ListCommand.self,
            SearchCommand.self,
            ShowCommand.self,
            ThemesCommand.self,
            TimelineCommand.self,
            ExportCommand.self,
        ],
        defaultSubcommand: nil
    )
}
