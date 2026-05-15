import ArgumentParser
import Foundation

struct SkillCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "skill",
        abstract: "Manage the Claude Code transcription skill.",
        subcommands: [PrintSkill.self, InstallSkill.self]
    )
}

struct PrintSkill: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "print",
        abstract: "Print the skill markdown to stdout."
    )

    func run() throws {
        print(SkillTemplate.content)
    }
}

struct InstallSkill: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "install",
        abstract: "Install the skill to ~/.claude/skills/transgribe/SKILL.md."
    )

    func run() throws {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let skillDir = home.appendingPathComponent(".claude/skills/transgribe")
        let skillFile = skillDir.appendingPathComponent("SKILL.md")

        let exists = FileManager.default.fileExists(atPath: skillFile.path)

        try FileManager.default.createDirectory(
            at: skillDir,
            withIntermediateDirectories: true
        )
        try SkillTemplate.content.write(to: skillFile, atomically: true, encoding: .utf8)

        if exists {
            print("Updated skill at \(skillFile.path)")
        } else {
            print("Installed skill to \(skillFile.path)")
        }
    }
}
