class AppleNativeTranscribe < Formula
  desc "Native macOS 26+ transcription via Apple's SpeechAnalyzer"
  homepage "https://github.com/mweinbach/max-skills"
  url "https://github.com/mweinbach/max-skills/releases/download/v0.1.0/apple-native-transcribe-0.1.0-macos-arm64.tar.gz"
  sha256 "595188e7fb3c4369f5e1c736b4fd6ee0c383fc81c8c406f1c7a1f59a411a89c6"
  version "0.1.0"

  depends_on macos: :tahoe
  depends_on arch: :arm64

  def install
    bin.install "apple-native-transcribe"
  end

  test do
    assert_match "Usage:", shell_output("#{bin}/apple-native-transcribe --help")
  end
end
