enum SkillTemplate {
    static let content = """
        ---
        name: transgribe
        description: Use when the user wants to transcribe audio (m4a, mp3, wav, mp4, caf, aiff), clean up an existing transcript, or work with a recording they want turned into text. Handles transcription via the local gribe CLI plus a correction pass that flags ambiguities for the user to resolve.
        ---

        # Audio transcription with gribe

        This skill transcribes audio files using the `gribe` CLI and then does a correction pass on the raw output, surfacing genuinely ambiguous passages for the user to disambiguate rather than guessing.

        ## When to use this

        Trigger when the user:
        - Mentions an audio file (extensions: wav, mp3, m4a, mp4, caf, aiff) and any desire for text
        - Asks to "transcribe," "get a transcript of," "type up," or "clean up" a recording
        - Pastes a path to an audio file with no other context

        If the user has a transcript already and just wants editorial cleanup with no audio involved, this skill is not needed — handle it as a normal editing request.

        ## Locating the audio file

        Read the path from the conversation. The user might give it as an argument, paste it mid-sentence, or refer to "the file I uploaded." If the path is ambiguous or missing, ask once before proceeding.

        Verify the file exists and is a supported format:

        ```bash
        file <audio-path>
        ```

        If the format is unsupported, tell the user what gribe accepts and stop.

        ## Running gribe

        Invoke `gribe` directly — the install location is handled by the user's PATH. Do not search build directories or attempt to compile from source; if `gribe` is not on PATH, tell the user to install it and stop.

        Check available models and whether the user has a configured default:

        ```bash
        gribe models list
        gribe config get default-model   # prints the configured default, or exits non-zero if unset
        ```

        `gribe transcribe` requires a model — it does not auto-select one. Decide which model to use in this order of precedence:

        1. **The user's stated preference.** If they asked for a specific model, or for speed/accuracy, or the audio is a language they named, honor that by passing `--model <id>`.
        2. **The user's configured default.** If the user hasn't expressed a preference and `gribe config get default-model` returns a value, honor it: run `gribe transcribe` WITHOUT `--model` so gribe uses the default. (If that model isn't downloaded yet, gribe fetches it on first use — mention that to the user.)
        3. **A sensible pick.** If there's no preference and no configured default, choose one yourself, pass it with `--model`, and tell the user. Default to `whisper-small.en` (balanced English); use a multilingual model such as `parakeet-v3` or `nemotron-3.5-asr` if the audio is likely non-English, or a larger model for higher accuracy or a long recording (rough guide: over ~20 minutes, larger models become worth the wait).

        Representative models (run `gribe models list`, and `gribe models info <id>` for details, for the full set):
        - `whisper-small.en` (~250 MB) — English, balanced default
        - `whisper-large-v3` (~626 MB) — multilingual, best Whisper accuracy
        - `parakeet-v3` (~600 MB) — multilingual (25 languages), fast batch
        - `nemotron-3.5-asr` (~600 MB) — multilingual (40 languages)

        If you pick a model (case 1 or 3) that isn't installed, download it first and say so:

        ```bash
        gribe models download <model-id>
        ```

        Transcribe with JSON output and markup included so segment data and annotations (e.g. `[MUSIC]`) are available for the correction pass. Pass `--model` only for cases 1 and 3; omit it to honor the configured default (case 2):

        ```bash
        gribe transcribe <audio-path> --model <model-id> --format json --include-markup --no-progress
        ```

        ## Gathering context

        Whether to ask for context depends on the recording. Skip the question for short clips (under a couple of minutes) — the correction pass will catch most issues. For longer recordings, or when the initial transcript shows signs of struggling with jargon or proper nouns, ask the user briefly about:
        - Speakers and their roles
        - Topic or domain
        - Specific terms, names, or acronyms likely to appear

        Keep this to one question, not a checklist.

        ## Correction pass

        Review the raw transcript and produce three things internally:

        1. **A corrected version** — fix obvious errors (homophones, mangled technical terms, missing punctuation, run-on segments). Apply paragraph breaks where the speaker shifts topic.
        2. **High-confidence changes** — corrections you're sure about. Apply silently.
        3. **Genuine ambiguities** — passages where the original is plausibly wrong but the correct reading isn't clear from context. These get reviewed with the user.

        Be honest about the third category. A correction is only ambiguous if a competent listener with the same context might disagree. Do not pad the ambiguity list with cases you actually have a strong read on; it wastes the user's time and trains them to rubber-stamp.

        ## Reviewing ambiguities with the user

        For each genuine ambiguity, present:
        - The original text from the raw transcription
        - The proposed correction
        - A one-line explanation of why both readings are plausible

        Use the available question-asking tool to let the user pick the original, accept the proposed correction, or supply their own. Batch related ambiguities (same name spelled three ways, same technical term mistranscribed repeatedly) into a single question rather than asking three times.

        If there are no genuine ambiguities, skip this step entirely. Do not invent uncertainty to justify the workflow.

        ## Writing the output

        Write the final transcript to `<input-basename>.transcript.md` in the same directory as the input audio, unless the user has indicated they want it elsewhere.

        Format: plain Markdown. Paragraphs, no segment timestamps unless the user asked for them. If the user provided context (speakers, topic), include a short header noting the source file and any speaker labels.

        Tell the user the output path when done. Do not paste the full transcript back into the conversation unless it's short or the user asked to see it — for a long recording, the file is the deliverable.

        ## What this skill does not do

        - Real-time transcription
        - Translation (gribe transcribes in the audio's own language; for non-English audio, pick a multilingual model such as `parakeet-v3` or `nemotron-3.5-asr`)
        - Speaker diarization (gribe does not provide speaker labels; if the user needs them, say so up front)
        """
}
