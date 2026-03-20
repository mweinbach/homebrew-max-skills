# macos-transcribe

Native macOS 26+ CLI transcription using Apple's `SpeechAnalyzer` and `SpeechTranscriber`.

This tool only supports macOS 26 or newer.

Preferred install path:

```bash
brew install mweinbach/max-skills/apple-native-transcribe
```

To install the binary onto your `PATH`, run:

```bash
bash ./playground/macos-transcribe/scripts/install-system-wide.sh
```

To bundle the compiled binary into a single self-extracting shell script, run:

```bash
bash ./playground/macos-transcribe/scripts/package-standalone.sh
```

To prepare a GitHub release artifact and Homebrew formula, run:

```bash
bash ./playground/macos-transcribe/scripts/prepare-homebrew-release.sh \
  --version 0.1.0 \
  --github-owner your-user \
  --github-repo your-repo
```

## Build

```bash
swift build
```

## Usage

```bash
.build/debug/macos-transcribe --input "/path/to/audio.mp3" --output-dir "/tmp/transcript" --format json
```

The CLI always:

- writes the requested artifact to `output-dir`
- writes `transcript.debug.json` beside it
- prints a JSON manifest to stdout

Supported output formats:

- `json`
- `text`
- `srt`

Optional debug flags:

- `--debug-locale <locale-id>`
- `--debug-install-assets`
- `--debug-prewarm`
- `--debug-preset <transcription|alternatives|timeIndexed|progressive|timeIndexedProgressive>`
- `--debug-context <phrase>`

List supported locales:

```bash
.build/debug/macos-transcribe --list-locales
```
