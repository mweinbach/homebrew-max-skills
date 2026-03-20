import Darwin
import Foundation

do {
    let configuration = try CLIConfiguration.parse(arguments: Array(CommandLine.arguments.dropFirst()))
    let executableName = URL(fileURLWithPath: CommandLine.arguments.first ?? "apple-native-transcribe").lastPathComponent

    switch configuration.action {
    case .help:
        print(CLIConfiguration.helpText(executableName: executableName))
    case .listLocales:
        if #available(macOS 26.0, *) {
            let locales = await SpeechTranscriberService.supportedLocaleIdentifiers()
            let payload = ["supportedLocales": locales]
            let data = try JSONSerialization.data(withJSONObject: payload, options: [.prettyPrinted, .sortedKeys])
            print(String(decoding: data, as: UTF8.self))
        } else {
            throw CLIError.unavailable("SpeechTranscriber requires macOS 26.0 or newer.")
        }
    case .transcribe(let command):
        if #available(macOS 26.0, *) {
            let bundle = try await SpeechTranscriberService.transcribe(command: command)
            let manifest = try SpeechTranscriberService.writeArtifacts(bundle: bundle, command: command)
            let data = try JSONEncoder.prettyPrintedSorted.encode(manifest)
            print(String(decoding: data, as: UTF8.self))
        } else {
            throw CLIError.unavailable("SpeechTranscriber requires macOS 26.0 or newer.")
        }
    }
} catch let error as CLIError {
    emitError(error.localizedDescription)
    Darwin.exit(error.exitCode)
} catch {
    emitError(error.localizedDescription)
    Darwin.exit(1)
}

private func emitError(_ message: String) {
    guard let data = ("error: \(message)\n").data(using: .utf8) else {
        return
    }
    FileHandle.standardError.write(data)
}

private extension JSONEncoder {
    static var prettyPrintedSorted: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return encoder
    }
}
