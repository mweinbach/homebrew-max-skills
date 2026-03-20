import Foundation

enum OutputFormat: String, CaseIterable, Codable {
    case json
    case text
    case srt

    var fileName: String {
        switch self {
        case .json:
            return "transcript.json"
        case .text:
            return "transcript.txt"
        case .srt:
            return "transcript.srt"
        }
    }
}

enum DebugPreset: String, CaseIterable, Codable {
    case transcription
    case alternatives
    case timeIndexed
    case progressive
    case timeIndexedProgressive
}

struct TranscribeCommand: Equatable {
    let inputFile: String
    let outputDirectory: String
    let format: OutputFormat
    let debugLocaleIdentifier: String?
    let debugInstallAssets: Bool
    let debugPrewarm: Bool
    let debugPreset: DebugPreset
    let debugContextualStrings: [String]
}

enum CommandAction: Equatable {
    case help
    case listLocales
    case transcribe(TranscribeCommand)
}

struct CLIConfiguration: Equatable {
    let action: CommandAction

    static func parse(arguments: [String]) throws -> CLIConfiguration {
        if arguments.isEmpty {
            return CLIConfiguration(action: .help)
        }

        var inputFile: String?
        var outputDirectory: String?
        var format: OutputFormat?
        var debugLocaleIdentifier: String?
        var debugInstallAssets = false
        var debugPrewarm = false
        var debugPreset = DebugPreset.timeIndexed
        var debugContextualStrings: [String] = []
        var positional: [String] = []
        var wantsHelp = false
        var wantsLocaleList = false

        var index = 0
        while index < arguments.count {
            let argument = arguments[index]
            switch argument {
            case "--help", "-h":
                wantsHelp = true
            case "--list-locales":
                wantsLocaleList = true
            case "--input":
                inputFile = try consumeValue(for: argument, in: arguments, index: &index)
            case "--output-dir":
                outputDirectory = try consumeValue(for: argument, in: arguments, index: &index)
            case "--format":
                let rawValue = try consumeValue(for: argument, in: arguments, index: &index)
                guard let parsed = OutputFormat(rawValue: rawValue) else {
                    throw CLIError.usage("Unsupported format '\(rawValue)'. Expected one of: \(OutputFormat.allCases.map(\.rawValue).joined(separator: ", ")).")
                }
                format = parsed
            case "--debug-locale":
                debugLocaleIdentifier = try consumeValue(for: argument, in: arguments, index: &index)
            case "--debug-install-assets":
                debugInstallAssets = true
            case "--debug-prewarm":
                debugPrewarm = true
            case "--debug-preset":
                let rawValue = try consumeValue(for: argument, in: arguments, index: &index)
                guard let parsed = DebugPreset(rawValue: rawValue) else {
                    throw CLIError.usage("Unsupported debug preset '\(rawValue)'. Expected one of: \(DebugPreset.allCases.map(\.rawValue).joined(separator: ", ")).")
                }
                debugPreset = parsed
            case "--debug-context":
                debugContextualStrings.append(try consumeValue(for: argument, in: arguments, index: &index))
            default:
                if argument.hasPrefix("-") {
                    throw CLIError.usage("Unknown argument '\(argument)'.")
                }
                positional.append(argument)
            }
            index += 1
        }

        if wantsHelp {
            return CLIConfiguration(action: .help)
        }

        if wantsLocaleList {
            return CLIConfiguration(action: .listLocales)
        }

        if positional.count > 3 {
            throw CLIError.usage("Too many positional arguments. Expected at most: <input-file> <output-dir> <format>.")
        }

        if inputFile == nil, positional.indices.contains(0) {
            inputFile = positional[0]
        }
        if outputDirectory == nil, positional.indices.contains(1) {
            outputDirectory = positional[1]
        }
        if format == nil, positional.indices.contains(2) {
            guard let parsed = OutputFormat(rawValue: positional[2]) else {
                throw CLIError.usage("Unsupported format '\(positional[2])'. Expected one of: \(OutputFormat.allCases.map(\.rawValue).joined(separator: ", ")).")
            }
            format = parsed
        }

        guard let inputFile else {
            throw CLIError.usage("Missing input file. Pass --input <path> or provide it as the first positional argument.")
        }
        guard let outputDirectory else {
            throw CLIError.usage("Missing output directory. Pass --output-dir <path> or provide it as the second positional argument.")
        }
        guard let format else {
            throw CLIError.usage("Missing format. Pass --format <json|text|srt> or provide it as the third positional argument.")
        }

        return CLIConfiguration(
            action: .transcribe(
                TranscribeCommand(
                    inputFile: inputFile,
                    outputDirectory: outputDirectory,
                    format: format,
                    debugLocaleIdentifier: debugLocaleIdentifier,
                    debugInstallAssets: debugInstallAssets,
                    debugPrewarm: debugPrewarm,
                    debugPreset: debugPreset,
                    debugContextualStrings: debugContextualStrings
                )
            )
        )
    }

    static func helpText(executableName: String) -> String {
        """
        Usage:
          \(executableName) --input <audio-file> --output-dir <directory> --format <json|text|srt>
          \(executableName) <audio-file> <directory> <json|text|srt>
          \(executableName) --list-locales

        Primary arguments:
          --input <path>          Audio file to transcribe.
          --output-dir <path>     Directory where the CLI writes artifacts.
          --format <format>       One of: json, text, srt.

        Debug arguments:
          --debug-locale <id>             Override the locale instead of using the current locale.
          --debug-install-assets          Download missing on-device Speech assets when required.
          --debug-prewarm                 Preload Speech resources before analysis.
          --debug-preset <preset>         One of: transcription, alternatives, timeIndexed, progressive, timeIndexedProgressive.
          --debug-context <string>        Repeatable contextual phrases to bias transcription.

        Output:
          The command writes the requested transcript artifact into the output directory,
          always writes transcript.debug.json beside it, and prints a JSON manifest to stdout.
        """
    }

    private static func consumeValue(for flag: String, in arguments: [String], index: inout Int) throws -> String {
        let valueIndex = index + 1
        guard arguments.indices.contains(valueIndex) else {
            throw CLIError.usage("Missing value for \(flag).")
        }
        index = valueIndex
        return arguments[valueIndex]
    }
}

enum CLIError: LocalizedError {
    case usage(String)
    case unavailable(String)
    case fileSystem(String)
    case inputFileNotFound(String)
    case unsupportedLocale(String)
    case assetInstallationRequired(String)
    case transcriptionFailed(String)

    var errorDescription: String? {
        switch self {
        case .usage(let message),
             .unavailable(let message),
             .fileSystem(let message),
             .inputFileNotFound(let message),
             .unsupportedLocale(let message),
             .assetInstallationRequired(let message),
             .transcriptionFailed(let message):
            return message
        }
    }

    var exitCode: Int32 {
        switch self {
        case .usage:
            return 64
        case .inputFileNotFound:
            return 66
        case .unsupportedLocale:
            return 65
        case .assetInstallationRequired:
            return 69
        case .unavailable, .fileSystem, .transcriptionFailed:
            return 1
        }
    }
}
