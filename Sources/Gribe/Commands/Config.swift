import ArgumentParser
import Foundation
import TransgribeCore

struct ConfigCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "config",
        abstract: "Get and set gribe configuration values.",
        subcommands: [
            ConfigList.self,
            ConfigGet.self,
            ConfigSet.self,
            ConfigUnset.self,
            ConfigPath.self,
            ConfigKeys.self,
        ]
    )
}

private func parseKey(_ raw: String) throws -> Config.Key {
    guard let key = Config.Key(rawValue: raw) else {
        let valid = Config.Key.allCases.map(\.rawValue).joined(separator: ", ")
        throw ValidationError("Unknown config key '\(raw)'. Valid keys: \(valid)")
    }
    return key
}

struct ConfigList: ParsableCommand {
    static let configuration = CommandConfiguration(commandName: "list", abstract: "List all set config values.")
    func run() throws {
        let config = try Config.load()
        let settings = config.allSettings()
        if settings.isEmpty {
            print("No configuration set. File: \(Config.configFileURL().path)")
            return
        }
        for setting in settings {
            print("\(setting.key) = \(setting.value)")
        }
    }
}

struct ConfigGet: ParsableCommand {
    static let configuration = CommandConfiguration(commandName: "get", abstract: "Print one config value.")
    @Argument(help: "Config key.") var key: String
    func run() throws {
        let keyObj = try parseKey(key)
        let config = try Config.load()
        guard let value = config.value(forKey: keyObj) else {
            throw ExitCode(1)
        }
        print(value)
    }
}

struct ConfigSet: ParsableCommand {
    static let configuration = CommandConfiguration(commandName: "set", abstract: "Set a config value.")
    @Argument(help: "Config key.") var key: String
    @Argument(help: "Value to store.") var value: String
    func run() throws {
        let keyObj = try parseKey(key)
        try validate(key: keyObj, value: value)
        var config = try Config.load()
        config.setValue(value, forKey: keyObj)
        try config.save()
        print("Set \(keyObj.rawValue) = \(value)")
    }

    private func validate(key: Config.Key, value: String) throws {
        switch key {
        case .defaultModel:
            guard ModelRegistry.model(forId: value) != nil else {
                let ids = ModelRegistry.availableModels.map(\.id).joined(separator: ", ")
                throw ValidationError("Unknown model '\(value)'. Available: \(ids)")
            }
        case .defaultFormat:
            guard OutputFormat(rawValue: value) != nil else {
                let formats = OutputFormat.allCases.map(\.rawValue).joined(separator: ", ")
                throw ValidationError("Invalid format '\(value)'. Available: \(formats)")
            }
        case .defaultIncludeMarkup:
            guard Bool(value) != nil else {
                throw ValidationError("Invalid bool '\(value)'. Use true or false.")
            }
        case .defaultLanguage:
            break // free-form language code / locale / "auto"
        case .modelsDir:
            guard value.hasPrefix("/") || value == "~" || value.hasPrefix("~/") else {
                throw ValidationError("Invalid path '\(value)'. Use an absolute path or one starting with ~/.")
            }
        }
    }
}

struct ConfigUnset: ParsableCommand {
    static let configuration = CommandConfiguration(commandName: "unset", abstract: "Remove a config value.")
    @Argument(help: "Config key.") var key: String
    func run() throws {
        let keyObj = try parseKey(key)
        var config = try Config.load()
        config.removeValue(forKey: keyObj)
        try config.save()
        print("Unset \(keyObj.rawValue)")
    }
}

struct ConfigPath: ParsableCommand {
    static let configuration = CommandConfiguration(commandName: "path", abstract: "Print the config file path.")
    func run() throws {
        print(Config.configFileURL().path)
    }
}

struct ConfigKeys: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "keys",
        abstract: "List valid config keys, their allowed values, and current settings."
    )

    func run() throws {
        let config = try Config.load()
        let modelIds = ModelRegistry.availableModels.map(\.id).joined(separator: " | ")
        let formats = OutputFormat.allCases.map(\.rawValue).joined(separator: " | ")
        for key in Config.Key.allCases {
            let allowed: String = switch key {
            case .defaultModel: modelIds
            case .defaultLanguage: "<language code | locale | auto>"
            case .defaultFormat: formats
            case .defaultIncludeMarkup: "true | false"
            case .modelsDir: "<absolute path | ~/path>"
            }
            let current = config.value(forKey: key) ?? "(unset)"
            print("\(key.rawValue)")
            print("    allowed: \(allowed)")
            print("    current: \(current)")
        }
    }
}
