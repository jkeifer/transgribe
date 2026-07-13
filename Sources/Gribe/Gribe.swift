import ArgumentParser

@main
struct Gribe: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "gribe",
        abstract: "Transcribe audio recordings using local ML models.",
        subcommands: [
            TranscribeCommand.self,
            ModelsCommand.self,
            ConfigCommand.self,
            SkillCommand.self,
            VersionCommand.self,
        ]
    )
}
