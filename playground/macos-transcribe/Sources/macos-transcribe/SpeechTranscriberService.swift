import AVFAudio
import CoreMedia
import Foundation
import Speech

@available(macOS 26.0, *)
struct TranscriptOutput: Codable {
    let transcript: String
    let localeIdentifier: String
    let segments: [TranscriptSegment]
}

@available(macOS 26.0, *)
struct TranscriptDebugBundle: Codable {
    let inputFile: String
    let localeIdentifier: String
    let selectedLocaleIdentifiers: [String]
    let preset: DebugPreset
    let initialAssetStatus: String
    let finalAssetStatus: String
    let installedAssetsDuringRun: Bool
    let transcript: String
    let segments: [TranscriptSegment]
}

@available(macOS 26.0, *)
struct TranscriptSegment: Codable {
    let text: String
    let isFinal: Bool
    let startSeconds: Double
    let endSeconds: Double
    let durationSeconds: Double
    let resultsFinalizationSeconds: Double
    let alternatives: [String]
    let spans: [TranscriptSpan]
}

@available(macOS 26.0, *)
struct TranscriptSpan: Codable {
    let text: String
    let startSeconds: Double?
    let endSeconds: Double?
    let confidence: Double?
}

@available(macOS 26.0, *)
struct TranscriptManifest: Codable {
    let ok: Bool
    let inputFile: String
    let outputDirectory: String
    let format: OutputFormat
    let transcriptFile: String
    let debugFile: String
    let localeIdentifier: String
    let segmentCount: Int
    let finalSegmentCount: Int
}

@available(macOS 26.0, *)
enum SpeechTranscriberService {
    static func supportedLocaleIdentifiers() async -> [String] {
        let locales = await SpeechTranscriber.supportedLocales
        return locales.map(\.identifier).sorted()
    }

    static func transcribe(command: TranscribeCommand) async throws -> TranscriptDebugBundle {
        guard SpeechTranscriber.isAvailable else {
            throw CLIError.unavailable("SpeechTranscriber is not available on this machine.")
        }

        let inputURL = URL(fileURLWithPath: command.inputFile).standardizedFileURL
        guard FileManager.default.fileExists(atPath: inputURL.path) else {
            throw CLIError.inputFileNotFound("Input file not found: \(inputURL.path)")
        }

        let requestedLocale = if let debugLocaleIdentifier = command.debugLocaleIdentifier {
            Locale(identifier: debugLocaleIdentifier)
        } else {
            Locale.current
        }

        guard let resolvedLocale = await SpeechTranscriber.supportedLocale(equivalentTo: requestedLocale) else {
            throw CLIError.unsupportedLocale("SpeechTranscriber does not support locale '\(requestedLocale.identifier)'. Use --list-locales to inspect supported locales.")
        }

        let transcriber = SpeechTranscriber(locale: resolvedLocale, preset: command.debugPreset.speechPreset)
        let modules: [any SpeechModule] = [transcriber]
        let initialAssetStatus = await AssetInventory.status(forModules: modules)
        var installedAssetsDuringRun = false

        if let installationRequest = try await AssetInventory.assetInstallationRequest(supporting: modules) {
            guard command.debugInstallAssets else {
                throw CLIError.assetInstallationRequired(
                    "Speech assets for locale '\(resolvedLocale.identifier)' are not installed. Re-run with --debug-install-assets."
                )
            }
            writeStandardError("Installing Speech assets for locale \(resolvedLocale.identifier)...\n")
            try await installationRequest.downloadAndInstall()
            installedAssetsDuringRun = true
        }

        let finalAssetStatus = await AssetInventory.status(forModules: modules)
        let audioFile: AVAudioFile
        do {
            audioFile = try AVAudioFile(forReading: inputURL)
        } catch {
            throw CLIError.transcriptionFailed("Failed to open audio file '\(inputURL.path)': \(error.localizedDescription)")
        }

        let analyzer = SpeechAnalyzer(modules: modules)

        if !command.debugContextualStrings.isEmpty {
            let context = AnalysisContext()
            context.contextualStrings[.general] = command.debugContextualStrings
            try await analyzer.setContext(context)
        }

        if command.debugPrewarm {
            try await analyzer.prepareToAnalyze(in: audioFile.processingFormat)
        }

        let collector = Task<[SpeechTranscriber.Result], Error> {
            var collected: [SpeechTranscriber.Result] = []
            for try await result in transcriber.results {
                collected.append(result)
            }
            return collected
        }

        do {
            let finalTime = try await analyzer.analyzeSequence(from: audioFile)
            if let finalTime {
                try await analyzer.finalizeAndFinish(through: finalTime)
            } else {
                await analyzer.cancelAndFinishNow()
            }

            let rawResults = try await collector.value
            let segments = rawResults.map(makeSegment).filter { !$0.text.isEmpty }
            let transcript = buildTranscript(from: segments)

            return TranscriptDebugBundle(
                inputFile: inputURL.path,
                localeIdentifier: resolvedLocale.identifier,
                selectedLocaleIdentifiers: transcriber.selectedLocales.map(\.identifier),
                preset: command.debugPreset,
                initialAssetStatus: assetStatusString(initialAssetStatus),
                finalAssetStatus: assetStatusString(finalAssetStatus),
                installedAssetsDuringRun: installedAssetsDuringRun,
                transcript: transcript,
                segments: segments
            )
        } catch {
            collector.cancel()
            await analyzer.cancelAndFinishNow()
            throw CLIError.transcriptionFailed(error.localizedDescription)
        }
    }

    static func writeArtifacts(bundle: TranscriptDebugBundle, command: TranscribeCommand) throws -> TranscriptManifest {
        let outputDirectoryURL = URL(fileURLWithPath: command.outputDirectory, isDirectory: true).standardizedFileURL
        do {
            try FileManager.default.createDirectory(at: outputDirectoryURL, withIntermediateDirectories: true)
        } catch {
            throw CLIError.fileSystem("Failed to create output directory '\(outputDirectoryURL.path)': \(error.localizedDescription)")
        }

        let transcriptURL = outputDirectoryURL.appendingPathComponent(command.format.fileName)
        let debugURL = outputDirectoryURL.appendingPathComponent("transcript.debug.json")

        let transcriptData: Data
        switch command.format {
        case .json:
            let output = TranscriptOutput(
                transcript: bundle.transcript,
                localeIdentifier: bundle.localeIdentifier,
                segments: bundle.segments
            )
            transcriptData = try prettyJSONData(from: output)
        case .text:
            transcriptData = Data((bundle.transcript + "\n").utf8)
        case .srt:
            transcriptData = Data((makeSRT(from: bundle.segments) + "\n").utf8)
        }

        do {
            try transcriptData.write(to: transcriptURL, options: .atomic)
            try prettyJSONData(from: bundle).write(to: debugURL, options: .atomic)
        } catch {
            throw CLIError.fileSystem("Failed to write transcription artifacts: \(error.localizedDescription)")
        }

        return TranscriptManifest(
            ok: true,
            inputFile: bundle.inputFile,
            outputDirectory: outputDirectoryURL.path,
            format: command.format,
            transcriptFile: transcriptURL.path,
            debugFile: debugURL.path,
            localeIdentifier: bundle.localeIdentifier,
            segmentCount: bundle.segments.count,
            finalSegmentCount: bundle.segments.filter(\.isFinal).count
        )
    }

    private static func prettyJSONData<T: Encodable>(from value: T) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(value)
    }

    private static func makeSegment(from result: SpeechTranscriber.Result) -> TranscriptSegment {
        let text = plainText(from: result.text)
        let startSeconds = seconds(result.range.start) ?? 0
        let endSeconds = seconds(CMTimeRangeGetEnd(result.range)) ?? startSeconds
        let durationSeconds = seconds(result.range.duration) ?? max(0, endSeconds - startSeconds)
        let resultsFinalizationSeconds = seconds(result.resultsFinalizationTime) ?? endSeconds

        return TranscriptSegment(
            text: text,
            isFinal: result.isFinal,
            startSeconds: startSeconds,
            endSeconds: endSeconds,
            durationSeconds: durationSeconds,
            resultsFinalizationSeconds: resultsFinalizationSeconds,
            alternatives: result.alternatives.map(plainText(from:)),
            spans: makeSpans(from: result.text)
        )
    }

    private static func makeSpans(from text: AttributedString) -> [TranscriptSpan] {
        var spans: [TranscriptSpan] = []

        for run in text.runs {
            let runText = String(text[run.range].characters).trimmingCharacters(in: .whitespacesAndNewlines)
            guard !runText.isEmpty else {
                continue
            }

            let timeRange = run.audioTimeRange
            let startSeconds = timeRange.flatMap { seconds($0.start) }
            let endSeconds = timeRange.flatMap { seconds(CMTimeRangeGetEnd($0)) }

            spans.append(
                TranscriptSpan(
                    text: runText,
                    startSeconds: startSeconds,
                    endSeconds: endSeconds,
                    confidence: run.transcriptionConfidence
                )
            )
        }

        return spans
    }

    private static func buildTranscript(from segments: [TranscriptSegment]) -> String {
        let finalSegments = segments.filter(\.isFinal)
        let source = finalSegments.isEmpty ? segments : finalSegments
        return source
            .map(\.text)
            .joined(separator: " ")
            .trimmingCharacters(in: CharacterSet.whitespacesAndNewlines)
    }

    private static func makeSRT(from segments: [TranscriptSegment]) -> String {
        let finalSegments = segments.filter(\.isFinal)
        let source = finalSegments.isEmpty ? segments : finalSegments

        return source.enumerated().map { index, segment in
            [
                String(index + 1),
                "\(formatSRTTimestamp(segment.startSeconds)) --> \(formatSRTTimestamp(segment.endSeconds))",
                segment.text
            ].joined(separator: "\n")
        }.joined(separator: "\n\n")
    }

    private static func formatSRTTimestamp(_ seconds: Double) -> String {
        let totalMilliseconds = Int((seconds * 1000).rounded())
        let hours = totalMilliseconds / 3_600_000
        let minutes = (totalMilliseconds % 3_600_000) / 60_000
        let remainingMilliseconds = totalMilliseconds % 60_000
        let secs = remainingMilliseconds / 1000
        let milliseconds = remainingMilliseconds % 1000
        return String(format: "%02d:%02d:%02d,%03d", hours, minutes, secs, milliseconds)
    }

    private static func plainText(from text: AttributedString) -> String {
        String(text.characters).trimmingCharacters(in: CharacterSet.whitespacesAndNewlines)
    }

    private static func seconds(_ time: CMTime) -> Double? {
        let value = CMTimeGetSeconds(time)
        return value.isFinite ? value : nil
    }

    private static func assetStatusString(_ status: AssetInventory.Status) -> String {
        switch status {
        case .unsupported:
            return "unsupported"
        case .supported:
            return "supported"
        case .downloading:
            return "downloading"
        case .installed:
            return "installed"
        @unknown default:
            return "unknown"
        }
    }
}

@available(macOS 26.0, *)
extension DebugPreset {
    var speechPreset: SpeechTranscriber.Preset {
        switch self {
        case .transcription:
            return .transcription
        case .alternatives:
            return .transcriptionWithAlternatives
        case .timeIndexed:
            return .timeIndexedTranscriptionWithAlternatives
        case .progressive:
            return .progressiveTranscription
        case .timeIndexedProgressive:
            return .timeIndexedProgressiveTranscription
        }
    }
}

private func writeStandardError(_ message: String) {
    guard let data = message.data(using: .utf8) else {
        return
    }
    FileHandle.standardError.write(data)
}
