# transgribe

A macOS CLI tool for transcribing audio recordings locally using [WhisperKit](https://github.com/argmaxinc/WhisperKit) on Apple Silicon. All processing runs on-device via CoreML and the Apple Neural Engine — no cloud APIs, no data leaves your machine.

## Requirements

- macOS 14.2+
- Apple Silicon (M1 or later)
- Swift 6.1+

## Installation

Download the latest binary from [GitHub Releases](https://github.com/jkeifer/transgribe/releases):

```bash
curl -L -o gribe https://github.com/jkeifer/transgribe/releases/latest/download/gribe
chmod +x gribe
cp gribe /usr/local/bin/
```

Or build from source:

```bash
swift build -c release
cp .build/release/gribe /usr/local/bin/
```

## Quick start

```bash
# Download a model
gribe models download whisper-large-v3

# Transcribe an audio file
gribe transcribe recording.m4a
```

## Usage

### Transcription

```bash
gribe transcribe recording.m4a                          # Plain text output, best available model
gribe transcribe recording.m4a --format json             # JSON output with segments and language
gribe transcribe recording.mp3 --model whisper-small.en  # Use a specific model
gribe transcribe recording.m4a --include-markup          # Keep [MUSIC], [BLANK_AUDIO], etc.
gribe transcribe recording.m4a --no-progress             # Suppress progress bar
gribe transcribe recording.m4a -v                        # Show status messages on stderr
gribe transcribe recording.m4a -vv                       # Extra detail on stderr (timing, paths)
gribe transcribe recording.m4a --language en             # Language hint (default: en)
```

Supported audio formats: WAV, MP3, M4A, MP4, CAF, AIFF.

Output defaults are optimized for human use on a terminal:
- **Format**: plain text (use `--format json` for structured output with segments and language)
- **Markup**: stripped — model annotations like `[MUSIC]` and `[BLANK_AUDIO]` are removed (use `--include-markup` to preserve)
- **Progress**: a progress bar is shown on stderr (use `--no-progress` to suppress)
- **Verbosity**: silent by default; `-v` adds status messages, `-vv` adds timing and path detail

When no `--model` is specified, `gribe` automatically selects the highest-quality downloaded model. Progress bars are tty-aware: they use in-place overwriting on a terminal and fall back to line-based output when stderr is piped.

### Model management

```bash
gribe models list                                  # Show available models, download status, and default
gribe models download whisper-large-v3             # Download a model
gribe models download whisper-large-v3 --force     # Re-download even if already present
gribe models download whisper-large-v3 --no-progress  # Suppress download progress bar
gribe models remove whisper-tiny.en                # Delete a downloaded model
gribe models path                                  # Print model storage directory
```

### Available models

| Model ID | Size | Quality |
|---|---|---|
| `whisper-tiny.en` | ~153 MB | Lowest |
| `whisper-small.en` | ~250 MB | Low |
| `whisper-medium.en` | ~1.5 GB | Medium |
| `whisper-large-v3` | ~626 MB | Highest |

The large-v3 model is smaller than medium because it uses a quantized CoreML variant. `gribe models list` marks the auto-selected default model.

### Claude Code skill

```bash
gribe skill print                        # Print the skill markdown to stdout
gribe skill install                      # Install to ~/.claude/skills/transgribe/SKILL.md
```

The `transgribe` skill is embedded in the binary. Running `gribe skill install` writes it to your Claude Code skills directory so Claude can use `gribe` for transcription with automatic correction and disambiguation. The skill invokes gribe with `--format json --include-markup --no-progress` for structured output suited to programmatic processing.

### Model storage

Models are stored following the XDG Base Directory Specification:

- `$XDG_DATA_HOME/transgribe/models/` if `XDG_DATA_HOME` is set
- `~/.local/share/transgribe/models/` otherwise

## Architecture

The project is split into two targets:

- **Gribe** — CLI executable built with [swift-argument-parser](https://github.com/apple/swift-argument-parser)
- **TransgribeCore** — Library containing the transcription engine, model management, and audio processing

Core abstractions are protocol-based for extensibility:

- `AudioSource` — provides audio as 16kHz mono WAV with temp file cleanup (file-based currently; mic/system audio planned)
- `TranscriptionBackend` — pluggable transcription engine with progress callback (WhisperKit currently)

## Contributing

### Prerequisites

- Swift 6.1+ (ships with Xcode 16.3+)
- [Homebrew](https://brew.sh/) (for lefthook)

### Setup

```bash
brew install lefthook    # Git pre-commit hooks
lefthook install         # Activate hooks in this repo
swift build
```

### Linting and formatting

SwiftLint and SwiftFormat are managed as SPM dependencies — no separate install needed. SwiftLint runs automatically on every build as a build tool plugin. SwiftFormat is a command plugin run manually or via lefthook pre-commit hooks.

[Lefthook](https://github.com/evilmartians/lefthook) orchestrates pre-commit verification: it runs SwiftFormat (to fix formatting) and SwiftLint (in strict mode) on staged files before each commit. If SwiftFormat makes changes, the commit is blocked so you can review the reformatted files.

```bash
# Check formatting (lint mode, no changes)
swift package plugin --allow-writing-to-package-directory swiftformat --lint

# Fix formatting
swift package plugin --allow-writing-to-package-directory swiftformat

# Run SwiftLint manually
swift package plugin --allow-writing-to-package-directory swiftlint -- --strict

# Run all checks (same as CI)
lefthook run pre-commit --all-files
```

### Tests

```bash
swift test
```
