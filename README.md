# transgribe

A macOS CLI tool for transcribing audio recordings locally on Apple Silicon using a choice of on-device ML models: OpenAI Whisper (via [WhisperKit](https://github.com/argmaxinc/WhisperKit)) and NVIDIA Nemotron and Parakeet (via [FluidAudio](https://github.com/FluidInference/FluidAudio)). All processing runs on-device via CoreML and the Apple Neural Engine — no cloud APIs, no data leaves your machine.

## Requirements

- macOS 14.2+
- Apple Silicon (M1 or later)
- Swift 6.1+

Apple Silicon (arm64) macOS only.

### Homebrew

```bash
brew tap jkeifer/cookbook
brew install gribe
```

### Nix

Run without installing:

```bash
nix run github:jkeifer/homebrew-cookbook#gribe -- --help
```

Or add the flake to your configuration — it also provides an overlay and a
home-manager module (`programs.gribe`) that can manage the Claude Code skill and
gribe's config declaratively. See the
[cookbook](https://github.com/jkeifer/homebrew-cookbook).

Homebrew and Nix both install shell completions automatically.

### Prebuilt binary

Download the latest binary from [GitHub Releases](https://github.com/jkeifer/transgribe/releases):

```bash
curl -L -o gribe https://github.com/jkeifer/transgribe/releases/latest/download/gribe
chmod +x gribe
cp gribe /usr/local/bin/
```

### Build from source

```bash
swift build -c release
cp .build/release/gribe /usr/local/bin/
```

## Quick start

```bash
# Download a model
gribe models download parakeet-v3

# Set it as your default (so you don't pass --model every time)
gribe config set default-model parakeet-v3

# Transcribe an audio file
gribe transcribe recording.m4a
```

`gribe transcribe` requires a model: either configure a `default-model` (as
above) or pass `--model <id>` on each run.

## Usage

### Transcription

```bash
gribe transcribe recording.m4a                           # Plain text, using the configured default-model
gribe transcribe recording.m4a --format json             # JSON output with segments and language
gribe transcribe recording.mp3 --model whisper-small.en  # Use a specific model (overrides the default)
gribe transcribe recording.m4a --include-markup          # Keep [MUSIC], [BLANK_AUDIO], etc.
gribe transcribe recording.m4a --no-progress             # Suppress progress bar
gribe transcribe recording.m4a -v                        # Show status messages on stderr
gribe transcribe recording.m4a -vv                       # Extra detail on stderr (timing, paths)
gribe transcribe recording.m4a --language en             # Language hint (default: auto-detect)
```

Supported audio formats: WAV, MP3, M4A, MP4, CAF, AIFF.

Output defaults are optimized for human use on a terminal:
- **Format**: plain text (use `--format json` for structured output with segments and language)
- **Markup**: stripped — model annotations like `[MUSIC]` and `[BLANK_AUDIO]` are removed (use `--include-markup` to preserve)
- **Progress**: a progress bar is shown on stderr (use `--no-progress` to suppress)
- **Verbosity**: silent by default; `-v` adds status messages, `-vv` adds timing and path detail
- **Language**: auto-detected by default; pass `--language <code>` to hint a specific language

The output `language` field is `null` when the engine reports no detected language. Each of these defaults can also be set persistently via `gribe config` (see [Configuration](#configuration)) — command-line flags always override the configured value. Progress bars are tty-aware: they use in-place overwriting on a terminal and fall back to line-based output when stderr is piped.

### Model management

```bash
gribe models list                                  # List models with download status (marks the configured default)
gribe models info parakeet-v3                       # Show full details for one model
gribe models download parakeet-v3                   # Download a model
gribe models download parakeet-v3 --force           # Re-download even if already present
gribe models download parakeet-v3 --no-progress     # Suppress download progress bar
gribe models remove whisper-tiny.en                # Delete a downloaded model
gribe models path                                  # Print model storage directory
```

### Available models

| Model ID | Engine | Size | Languages |
|---|---|---|---|
| `whisper-tiny.en` | WhisperKit (CoreML) | ~153 MB | English |
| `whisper-small.en` | WhisperKit (CoreML) | ~250 MB | English |
| `whisper-medium.en` | WhisperKit (CoreML) | ~1.5 GB | English |
| `whisper-large-v3` | WhisperKit (CoreML) | ~626 MB | Multilingual |
| `nemotron-3.5-asr` | FluidAudio (CoreML) | ~600 MB | Multilingual (40 languages) |
| `parakeet-v2` | FluidAudio (CoreML) | ~600 MB | English |
| `parakeet-v3` | FluidAudio (CoreML) | ~600 MB | Multilingual (25 languages) |

Run `gribe models info <id>` for a fuller description of any model. `gribe models list` marks the model set as your `default-model`.

### Configuration

`gribe config` stores persistent defaults (git-style) so you don't need to repeat flags. Values are written to `$XDG_CONFIG_HOME/transgribe/config` (or `~/.config/transgribe/config`).

```bash
gribe config keys                                  # List all valid keys, allowed values, and current settings
gribe config set default-model parakeet-v3         # Model used when --model is omitted
gribe config set default-language en               # Language hint used when --language is omitted (else auto)
gribe config set default-format json               # Output format used when --format is omitted
gribe config set default-include-markup true       # Keep model markup by default
gribe config set models-dir ~/models/transgribe    # Override model storage location
gribe config get default-model                     # Print one value
gribe config list                                  # Show all set values
gribe config unset default-model                   # Remove a value
gribe config path                                  # Print the config file path
```

A command-line flag always overrides the corresponding configured default.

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

To use a different location, set `TRANSGRIBE_MODELS_DIR` or `gribe config set models-dir <path>` (absolute or `~/`-prefixed). Resolution order: `TRANSGRIBE_MODELS_DIR` → `models-dir` config → `$XDG_DATA_HOME` → `~/.local/share`.

## Shell completion

If you installed via Homebrew or Nix, completions are already installed — skip this section. The steps below are for the prebuilt-binary and build-from-source installs.

`gribe` generates completion scripts for bash, zsh, and fish via the built-in `--generate-completion-script` flag. Completions cover subcommands, model IDs, and config keys. `gribe` must be on your `PATH` — the script shells out to it for dynamic values.

**zsh:**

```bash
mkdir -p ~/.zsh/completions
gribe --generate-completion-script zsh > ~/.zsh/completions/_gribe
```

Then make sure the directory is on your `fpath` before `compinit` in `~/.zshrc`:

```zsh
fpath=(~/.zsh/completions $fpath)
autoload -Uz compinit && compinit
```

Reload with `exec zsh`. Homebrew users can instead write straight to `"$(brew --prefix)/share/zsh/site-functions/_gribe"`.

**bash:**

```bash
gribe --generate-completion-script bash > /usr/local/etc/bash_completion.d/gribe
```

**fish:**

```bash
gribe --generate-completion-script fish > ~/.config/fish/completions/gribe.fish
```

### nix-darwin / home-manager

The [cookbook flake](https://github.com/jkeifer/homebrew-cookbook) packages `gribe` with completions already installed (via `installShellFiles`). With `programs.zsh.enableCompletion = true;` (nix-darwin) — or under home-manager — the Nix profile's `share/zsh/site-functions` is on your `fpath`, so completions are picked up automatically with no manual step.

If you install the release binary without Nix, generate the script into a completions directory and put that directory on your `fpath` (e.g. via home-manager's `home.file.".zsh/completions/_gribe"`).

## Architecture

The project is split into two targets:

- **Gribe** — CLI executable built with [swift-argument-parser](https://github.com/apple/swift-argument-parser)
- **TransgribeCore** — Library containing the transcription engine, model management, and audio processing

Core abstractions are protocol-based for extensibility:

- `AudioSource` — provides audio as 16kHz mono WAV with temp file cleanup (file-based currently; mic/system audio planned)
- `TranscriptionBackend` — pluggable transcription engine with progress callback; a model's `TranscriptionEngine` selects the backend (WhisperKit, Nemotron, or Parakeet)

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
