import ArgumentParser

struct VersionCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "version",
        abstract: "Print the gribe version."
    )

    func run() throws {
        print("gribe \(GitInfo.tag)")
    }
}
