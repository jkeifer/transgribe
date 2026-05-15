import Foundation

/// Simple stderr logger with level-based verbosity and tty awareness.
///
/// - Level 0 (default): silent — no status output
/// - Level 1 (`-v`): normal status messages (model loading, progress, warnings)
/// - Level 2 (`-vv`): extra detail (timing, paths, conversion info)
///
/// Progress display is controlled separately via `showProgress` and is on by default.
public final class Logger: Sendable {
    public let level: Int
    public let showProgress: Bool
    /// Whether stderr is connected to a terminal (supports `\r` overwriting).
    public let isTTY: Bool

    public init(level: Int = 0, showProgress: Bool = true) {
        self.level = level
        self.showProgress = showProgress
        self.isTTY = isatty(STDERR_FILENO) != 0
    }

    /// Log a message at level 1 (shown with `-v` or higher).
    public func info(_ message: String) {
        guard level >= 1 else { return }
        fputs(message, stderr)
    }

    /// Log a message at level 2 (shown with `-vv` or higher).
    public func verbose(_ message: String) {
        guard level >= 2 else { return }
        fputs(message, stderr)
    }

    /// Log a progress update. Uses `\r` overwriting on a tty,
    /// otherwise prints each update on its own line.
    public func progress(_ message: String) {
        guard showProgress else { return }
        if isTTY {
            fputs("\r\(message)  ", stderr)
        } else {
            fputs("\(message)\n", stderr)
        }
    }

    /// Finish a tty progress line by printing a newline. No-op when not a tty.
    public func progressDone() {
        guard showProgress, isTTY else { return }
        fputs("\n", stderr)
    }
}
