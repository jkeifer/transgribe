import Foundation

/// User configuration persisted as a flat `key = value` text file
/// (git-config style) under the XDG config directory.
public struct Config: Sendable, Equatable {
    /// Known, validated configuration keys.
    public enum Key: String, CaseIterable, Sendable {
        case defaultModel = "default-model"
        case defaultLanguage = "default-language"
        case defaultFormat = "default-format"
        case defaultIncludeMarkup = "default-include-markup"
        case modelsDir = "models-dir"
    }

    private var values: [Key: String]

    public init(values: [Key: String] = [:]) {
        self.values = values
    }

    // MARK: Typed accessors

    public var defaultModel: String? {
        values[.defaultModel]
    }

    public var defaultLanguage: String? {
        values[.defaultLanguage]
    }

    public var defaultFormat: String? {
        values[.defaultFormat]
    }

    public var defaultIncludeMarkup: Bool? {
        values[.defaultIncludeMarkup].flatMap(Bool.init)
    }

    public var modelsDir: String? {
        values[.modelsDir]
    }

    // MARK: Generic access

    public func value(forKey key: Key) -> String? {
        values[key]
    }

    public mutating func setValue(_ value: String, forKey key: Key) {
        values[key] = value
    }

    public mutating func removeValue(forKey key: Key) {
        values.removeValue(forKey: key)
    }

    public func allSettings() -> [(key: String, value: String)] {
        Key.allCases.compactMap { key in
            values[key].map { (key.rawValue, $0) }
        }
    }

    // MARK: Parse / serialize

    public static func parse(_ text: String) -> Config {
        var values: [Key: String] = [:]
        for rawLine in text.split(separator: "\n", omittingEmptySubsequences: false) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            if line.isEmpty || line.hasPrefix("#") { continue }
            guard let separator = line.firstIndex(of: "=") else { continue }
            let keyStr = line[line.startIndex ..< separator].trimmingCharacters(in: .whitespaces)
            let valStr = line[line.index(after: separator)...].trimmingCharacters(in: .whitespaces)
            if let key = Key(rawValue: keyStr), !valStr.isEmpty {
                values[key] = valStr
            }
        }
        return Config(values: values)
    }

    public func serialize() -> String {
        allSettings().map { "\($0.key) = \($0.value)" }.joined(separator: "\n") + "\n"
    }

    // MARK: Paths

    public static func configDirectory(base: URL? = nil) -> URL {
        let root: URL = if let base {
            base
        } else if let xdg = ProcessInfo.processInfo.environment["XDG_CONFIG_HOME"], !xdg.isEmpty {
            URL(fileURLWithPath: xdg)
        } else {
            FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".config")
        }
        return root.appendingPathComponent("transgribe")
    }

    public static func configFileURL(base: URL? = nil) -> URL {
        configDirectory(base: base).appendingPathComponent("config")
    }

    // MARK: IO

    public static func load(base: URL? = nil) throws -> Config {
        let url = configFileURL(base: base)
        guard FileManager.default.fileExists(atPath: url.path) else { return Config() }
        let text = try String(contentsOf: url, encoding: .utf8)
        return parse(text)
    }

    public func save(base: URL? = nil) throws {
        let dir = Config.configDirectory(base: base)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try serialize().write(to: Config.configFileURL(base: base), atomically: true, encoding: .utf8)
    }

    // MARK: Default resolution (flag > config > built-in)

    public static func resolveLanguage(flag: String?, config: String?) -> String {
        flag ?? config ?? "auto"
    }

    public static func resolveFormat(flag: String?, config: String?) -> String {
        flag ?? config ?? "text"
    }

    public static func resolveIncludeMarkup(flag: Bool?, config: Bool?) -> Bool {
        flag ?? config ?? false
    }
}
