# transgribe

macOS CLI tool for transcribing audio recordings using local ML models on Apple Silicon.

## Building

```bash
swift build                          # Debug build
swift build -c release               # Release build (binary at .build/release/gribe)
```

## Testing

```bash
swift test
```

## Installation

Copy the release binary to your PATH:
```bash
cp .build/release/gribe /usr/local/bin/
```

Or add `.build/release/` to your `$PATH`.

## Usage

```bash
# Model management
gribe models list                                       # Show available models + download status
gribe models info <id>                                  # Show full details for a model
gribe models download whisper-large-v3                  # Download a model
gribe models download whisper-large-v3 --force          # Re-download even if present
gribe models download whisper-large-v3 --no-progress    # Suppress download progress bar
gribe models remove whisper-tiny.en                     # Delete a model
gribe models path                                       # Print model storage directory

# Transcription (output defaults: plain text, no markup, progress bar on)
gribe transcribe recording.m4a --model whisper-large-v3 # Transcribe with specified model (required)
gribe transcribe recording.m4a --format json            # JSON output with segments and language
gribe transcribe recording.mp3 --model whisper-small.en # Specific model
gribe transcribe recording.m4a --include-markup         # Keep [MUSIC], [BLANK_AUDIO], etc.
gribe transcribe recording.m4a --no-progress            # Suppress progress bar
gribe transcribe recording.m4a -v                       # Show status messages on stderr
gribe transcribe recording.m4a -vv                      # Extra detail on stderr (timing, paths)
gribe transcribe recording.m4a --language en            # Language hint (default: auto)

# Configuration (git-style)
gribe config keys                                  # List valid config keys + allowed values + current
gribe config list                                  # Show all set values
gribe config set default-model parakeet-v3         # Pin the default model
gribe config set default-language en               # Pin a default language (else auto)
gribe config set default-format json               # Default output format
gribe config set default-include-markup true       # Keep [MUSIC] etc. by default
gribe config set models-dir ~/models/transgribe     # Override model storage location
gribe config get default-model
gribe config unset default-model
gribe config path                                  # Print the config file path

# Claude Code skill
gribe skill print                   # Print the skill markdown to stdout
gribe skill install                 # Install skill to ~/.claude/skills/transgribe/SKILL.md
```

### Default behavior

- Output format: `text` (plain text, no timestamps). Use `--format json` for structured output.
- Markup: stripped by default (`[MUSIC]`, `[BLANK_AUDIO]`, special tokens removed). Use `--include-markup` to preserve.
- Progress: shown on stderr by default. Use `--no-progress` to suppress.
- Verbosity: silent by default. `-v` adds status messages, `-vv` adds timing/path detail.
- Progress bars are tty-aware: `\r`-overwriting on a terminal, line-based when stderr is piped.
- Language: `auto` (auto-detect). Resolution order: `--language` flag → `default-language` config → `auto`. Output is `null` when the engine reports no detected language.
- Model, format, and markup defaults: resolved via `--model`/`--format`/`--include-markup` flags → corresponding config values (`default-model`, `default-format`, `default-include-markup`) → built-in defaults.

### Skill defaults

The embedded skill (`SkillTemplate.swift`) calls gribe with `--format json --include-markup --no-progress` — JSON with annotations for the correction pass, no progress bar since Claude doesn't need one.

## Architecture

```
Plugins/
└── GitInfoPlugin/
    └── GitInfoPlugin.swift         # Build tool plugin: generates GitInfo.swift from git tags
Sources/
├── Gribe/                          # CLI executable
│   ├── Gribe.swift                 # Entry point, top-level command routing
│   ├── SkillTemplate.swift         # Embedded Claude Code skill markdown
│   └── Commands/
│       ├── Transcribe.swift        # gribe transcribe <file> [options]
│       ├── Models.swift            # gribe models list|download|remove|path
│       ├── Config.swift            # gribe config list|get|set|unset|path
│       ├── Skill.swift             # gribe skill print|install
│       └── Version.swift           # gribe version
└── TransgribeCore/                 # Library (testable, reusable)
    ├── AudioSource.swift           # AudioSource protocol + FileAudioSource (with temp file cleanup)
    ├── TranscriptionBackend.swift  # TranscriptionBackend protocol + RawTranscriptionResult
    ├── WhisperKitBackend.swift     # WhisperKit implementation (CoreML/ANE), markup stripping
    ├── NemotronBackend.swift       # Nemotron implementation (FluidAudio/CoreML)
    ├── ParakeetBackend.swift       # Parakeet implementation (FluidAudio/CoreML)
    ├── Segments.swift              # Generic segment model for CoreML engines
    ├── ParakeetSupport.swift       # Parakeet-specific helper utilities
    ├── BackendFactory.swift        # Factory for creating transcription backends by model
    ├── Config.swift                # Configuration management (git-style: list, get, set, unset)
    ├── ModelRegistry.swift         # Available models, download state, paths; TranscriptionEngine enum
    ├── ModelDownloader.swift       # WhisperKit model download with progress
    ├── Logger.swift                # Stderr logger: verbosity levels, progress display, tty awareness
    ├── Transcriber.swift           # Orchestrator: source -> backend -> result, progress callbacks
    ├── TranscriptionResult.swift   # Segments, timestamps, language, full text
    └── OutputFormatter.swift       # JSON (with language field), plain text formatters
```

- **Gribe** — CLI executable using swift-argument-parser
- **TransgribeCore** — Library with protocols for pluggable audio sources and transcription backends

### Key protocols

- `AudioSource` — provides audio as 16kHz mono WAV; includes `cleanup()` to remove temp files (file-based now, mic/system audio later)
- `TranscriptionBackend` — pluggable transcription engine with progress callback via `onProgress` (WhisperKit now, others later)

### Available models

| Model ID | Engine | Size | Language Support |
|----------|--------|------|------------------|
| `whisper-tiny.en` | WhisperKit (CoreML) | ~153 MB | English |
| `whisper-small.en` | WhisperKit (CoreML) | ~250 MB | English |
| `whisper-medium.en` | WhisperKit (CoreML) | ~1.5 GB | English |
| `whisper-large-v3` | WhisperKit (CoreML) | ~626 MB | Multilingual |
| `nemotron-3.5-asr` | FluidAudio (CoreML) | ~600 MB | Multilingual |
| `parakeet-v2` | FluidAudio (CoreML) | ~600 MB | English |
| `parakeet-v3` | FluidAudio (CoreML) | ~600 MB | 25 languages |

`gribe transcribe` requires a model — pass `--model <id>` or set `gribe config set default-model <id>`; with neither, it errors with instructions.

### Model storage

Models are stored following XDG Base Directory Specification:
- `$XDG_DATA_HOME/transgribe/models/` if `XDG_DATA_HOME` is set
- `~/.local/share/transgribe/models/` otherwise

To use a different location, set `TRANSGRIBE_MODELS_DIR` or `gribe config set models-dir <path>` (absolute or `~/`-prefixed). Resolution order: `TRANSGRIBE_MODELS_DIR` → `models-dir` config → `$XDG_DATA_HOME` → `~/.local/share`.

All engines store models under the models dir:
- `.../transgribe/models/whisperkit/models/argmaxinc/whisperkit-coreml/` for WhisperKit models
- `.../transgribe/models/nemotron-multilingual/` for Nemotron 3.5 ASR
- `.../transgribe/models/parakeet-tdt-0.6b-v2-coreml/` for Parakeet v2
- `.../transgribe/models/parakeet-tdt-0.6b-v3-coreml/` for Parakeet v3

### Claude Code skill

The `transgribe` skill is embedded in the `gribe` binary (`SkillTemplate.swift`). Run `gribe skill install` to write it to `~/.claude/skills/transgribe/SKILL.md`. The skill orchestrates gribe for transcription, then uses Claude to correct the raw transcript, flag ambiguities, and produce a polished output file.

## Linting and Formatting

SwiftLint and SwiftFormat are SPM-managed — no separate install needed.

- **SwiftLint** runs automatically on every `swift build` as a build tool plugin. Config: `.swiftlint.yml` (root) and `Tests/.swiftlint.yml` (child config that disables `force_cast` for tests).
- **SwiftFormat** is a command plugin run manually. Config: `.swiftformat`.

```bash
# Check formatting (lint mode, no changes)
swift package plugin --allow-writing-to-package-directory swiftformat --lint

# Fix formatting
swift package plugin --allow-writing-to-package-directory swiftformat

# Run SwiftLint manually
swift package plugin --allow-writing-to-package-directory swiftlint -- --strict
```

## Pre-commit Verification (Lefthook)

[Lefthook](https://github.com/evilmartians/lefthook) orchestrates git pre-commit hooks that run SwiftFormat and SwiftLint on staged files before each commit. Setup:

```bash
brew install lefthook
lefthook install
```

Config: `lefthook.yml`. SwiftFormat runs in fix mode but does NOT re-stage files — if formatting changes are needed, the commit is blocked and you review the changes with `git diff`.

To run the same checks against all files (as CI does):

```bash
lefthook run pre-commit --all-files
```

## Version Injection

The version string comes from git tags via a local `GitInfoPlugin` SPM build tool plugin (in `Plugins/GitInfoPlugin/`). It runs `git describe --tags --always` and generates a `GitInfo.swift` file with a `GitInfo.tag` constant. To set the version, create a git tag (e.g., `git tag v0.1.0`).

## CI/CD

### CI (`.github/workflows/ci.yml`)

Runs on push to `main` and pull requests targeting `main`:
1. **Lint job**: installs lefthook, runs `lefthook run pre-commit --all-files` on `macos-26`
2. **Test job**: `swift build` + `swift test` with code coverage upload to Codecov (depends on lint passing)

### Release (`.github/workflows/release.yml`)

Runs on GitHub release publish:
1. Builds release binary on `macos-26`
2. Packages as `gribe-macos-arm64.tar.gz`
3. Attaches to the GitHub release

## Dependencies

- [WhisperKit](https://github.com/argmaxinc/WhisperKit) — Whisper on CoreML for Apple Silicon
- [FluidAudio](https://github.com/FluidInference/FluidAudio) — CoreML ASR (Nemotron/Parakeet) on Apple Neural Engine
- [swift-argument-parser](https://github.com/apple/swift-argument-parser) — CLI framework
- [SwiftLintPlugins](https://github.com/SimplyDanny/SwiftLintPlugins) — SwiftLint as SPM build tool plugin
- [SwiftFormat](https://github.com/nicklockwood/SwiftFormat) — Code formatting (command plugin)
