import Testing
@testable import macos_transcribe

@Test func parsesFlagBasedInvocation() throws {
    let configuration = try CLIConfiguration.parse(
        arguments: [
            "--input", "sample.mp3",
            "--output-dir", "out",
            "--format", "json",
            "--debug-preset", "progressive",
            "--debug-context", "OpenAI",
            "--debug-context", "Cupertino"
        ]
    )

    #expect(
        configuration == CLIConfiguration(
            action: .transcribe(
                TranscribeCommand(
                    inputFile: "sample.mp3",
                    outputDirectory: "out",
                    format: .json,
                    debugLocaleIdentifier: nil,
                    debugInstallAssets: false,
                    debugPrewarm: false,
                    debugPreset: .progressive,
                    debugContextualStrings: ["OpenAI", "Cupertino"]
                )
            )
        )
    )
}

@Test func parsesPositionalInvocation() throws {
    let configuration = try CLIConfiguration.parse(arguments: ["sample.mp3", "out", "srt"])

    #expect(
        configuration == CLIConfiguration(
            action: .transcribe(
                TranscribeCommand(
                    inputFile: "sample.mp3",
                    outputDirectory: "out",
                    format: .srt,
                    debugLocaleIdentifier: nil,
                    debugInstallAssets: false,
                    debugPrewarm: false,
                    debugPreset: .timeIndexed,
                    debugContextualStrings: []
                )
            )
        )
    )
}

@Test func rejectsMissingFormat() throws {
    #expect(
        throws: CLIError.self,
        performing: {
            _ = try CLIConfiguration.parse(arguments: ["sample.mp3", "out"])
        }
    )
}
