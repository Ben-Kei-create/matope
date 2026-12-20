import AVFoundation

/// Plays the Japanese pronunciation. A recorded file (Resources/Audio/<id>.m4a)
/// wins when it exists; otherwise the ja-JP system voice reads the word.
@MainActor
final class PronunciationService {
    private let synthesizer = AVSpeechSynthesizer()
    private var player: AVAudioPlayer?
    private var configuredForSilentMode: Bool?

    var speed: SpeechSpeed = .natural
    var preferRecordedAudio = true
    /// Play even with the silent switch on (the person tapped to hear it).
    var playsInSilentMode = true

    func play(_ item: Onomatopoeia) {
        configureSessionIfNeeded()
        stop()

        if preferRecordedAudio,
           let name = item.audio ?? Optional(item.id),
           let url = AssetLocator.shared.url(for: name, kind: .audio),
           let audioPlayer = try? AVAudioPlayer(contentsOf: url) {
            player = audioPlayer
            audioPlayer.prepareToPlay()
            audioPlayer.play()
            return
        }

        let utterance = AVSpeechUtterance(string: item.reading ?? item.japanese)
        utterance.voice = Self.japaneseVoice
        let base = AVSpeechUtteranceDefaultSpeechRate
        utterance.rate = speed == .slow ? base * 0.7 : base * 0.92
        utterance.pitchMultiplier = 1.0
        utterance.preUtteranceDelay = 0
        synthesizer.speak(utterance)
    }

    func stop() {
        player?.stop()
        player = nil
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
    }

    /// Best available Japanese voice (enhanced/premium if the person has downloaded one).
    private static let japaneseVoice: AVSpeechSynthesisVoice? = {
        let voices = AVSpeechSynthesisVoice.speechVoices().filter { $0.language == "ja-JP" }
        let best = voices.max { $0.quality.rawValue < $1.quality.rawValue }
        return best ?? AVSpeechSynthesisVoice(language: "ja-JP")
    }()

    private func configureSessionIfNeeded() {
        guard configuredForSilentMode != playsInSilentMode else { return }
        configuredForSilentMode = playsInSilentMode
        let session = AVAudioSession.sharedInstance()
        if playsInSilentMode {
            // Plays even with the silent switch on, because the person tapped to hear it.
            try? session.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
        } else {
            // Follows the silent switch.
            try? session.setCategory(.ambient, mode: .spokenAudio, options: [.duckOthers])
        }
        try? session.setActive(true)
    }
}
