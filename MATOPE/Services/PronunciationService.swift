import AVFoundation

/// Plays the Japanese pronunciation. A recorded file
/// (Resources/Audio/<voice>/<id>_<voice>.m4a) wins when it exists; otherwise
/// the ja-JP system voice reads the word.
///
/// The audio session is switched on only while something plays and handed
/// back afterwards, so music from another app returns to full volume.
@MainActor
final class PronunciationService: NSObject {
    private let synthesizer = AVSpeechSynthesizer()
    private var player: AVAudioPlayer?
    /// The utterance in progress; delegate calls for older ones are ignored.
    private var currentUtterance: AVSpeechUtterance?
    private var configuredForSilentMode: Bool?
    /// Looked up again whenever iOS reports new voices (e.g. after the person
    /// downloads a better Japanese voice in Settings).
    private var cachedVoice: AVSpeechSynthesisVoice?
    private var voicesObserver: NSObjectProtocol?

    var speed: SpeechSpeed = .natural
    var preferRecordedAudio = true
    /// Which recorded voice to play. AppModel only sets a paid voice after a purchase.
    var voice: PronunciationVoice = .free
    /// Play even with the silent switch on (the person tapped to hear it).
    var playsInSilentMode = true

    override init() {
        super.init()
        synthesizer.delegate = self
        voicesObserver = NotificationCenter.default.addObserver(
            forName: AVSpeechSynthesizer.availableVoicesDidChangeNotification,
            object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.cachedVoice = nil }
        }
    }

    func play(_ item: Onomatopoeia) {
        stop()

        if preferRecordedAudio, let url = recordedAudioURL(for: item), playFile(url) { return }
        speak(text: item.reading ?? item.japanese, rateFactor: 0.92)
    }

    /// Plays a meaning's example sentence (recorded when available).
    func playExample(of item: Onomatopoeia, meaningIndex: Int) {
        stop()
        if preferRecordedAudio, let url = exampleAudioURL(for: item, meaningIndex: meaningIndex), playFile(url) {
            return
        }
        speak(text: item.meanings[meaningIndex].exampleJapanese, rateFactor: 0.88)
    }

    /// The chosen voice's file, else the free voice's, else a single unnamed
    /// recording (`audio` or the word ID). Nil means the system voice reads it.
    func recordedAudioURL(for item: Onomatopoeia) -> URL? {
        let base = item.audio ?? item.id
        return firstAudio(named: [voice.audioName(for: base), PronunciationVoice.free.audioName(for: base), base])
    }

    /// Example recordings are `<id>_<meaning number, 2 digits>_<voice>.m4a`
    /// (e.g. `00003_02_trencherd.m4a` for ゴロゴロ's second meaning), in
    /// Resources/Audio/examples/. The chosen voice wins, then the free voice.
    func exampleAudioURL(for item: Onomatopoeia, meaningIndex: Int) -> URL? {
        let base = String(format: "%@_%02d", item.id, meaningIndex + 1)
        return firstAudio(named: [voice.audioName(for: base), PronunciationVoice.free.audioName(for: base)])
    }

    private func firstAudio(named names: [String]) -> URL? {
        for name in names {
            if let url = AssetLocator.shared.url(for: name, kind: .audio) { return url }
        }
        return nil
    }

    /// Starts a recorded file. False when it can't be opened.
    private func playFile(_ url: URL) -> Bool {
        guard let audioPlayer = try? AVAudioPlayer(contentsOf: url) else { return false }
        activateSession()
        player = audioPlayer
        audioPlayer.delegate = self
        audioPlayer.prepareToPlay()
        audioPlayer.play()
        return true
    }

    /// Reads any Japanese text, e.g. an example sentence.
    func speak(text: String) {
        stop()
        speak(text: text, rateFactor: 0.88)
    }

    func stop() {
        player?.stop()
        player = nil
        currentUtterance = nil
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
    }

    private func speak(text: String, rateFactor: Float) {
        guard !text.isEmpty else { return }
        activateSession()
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = japaneseVoice
        let base = AVSpeechUtteranceDefaultSpeechRate
        utterance.rate = speed == .slow ? base * 0.7 : base * rateFactor
        utterance.pitchMultiplier = 1.0
        utterance.preUtteranceDelay = 0
        currentUtterance = utterance
        synthesizer.speak(utterance)
    }

    /// Best available Japanese voice (enhanced/premium if the person has downloaded one).
    private var japaneseVoice: AVSpeechSynthesisVoice? {
        if let cachedVoice { return cachedVoice }
        let voices = AVSpeechSynthesisVoice.speechVoices().filter { $0.language == "ja-JP" }
        let best = voices.max { $0.quality.rawValue < $1.quality.rawValue }
            ?? AVSpeechSynthesisVoice(language: "ja-JP")
        cachedVoice = best
        return best
    }

    private func activateSession() {
        let session = AVAudioSession.sharedInstance()
        if configuredForSilentMode != playsInSilentMode {
            configuredForSilentMode = playsInSilentMode
            if playsInSilentMode {
                // Plays even with the silent switch on, because the person tapped to hear it.
                try? session.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
            } else {
                // Follows the silent switch.
                try? session.setCategory(.ambient, mode: .spokenAudio, options: [.duckOthers])
            }
        }
        try? session.setActive(true)
    }

    /// Gives the audio back to other apps once nothing of ours is playing.
    private func deactivateSessionIfIdle() {
        guard currentUtterance == nil, player == nil else { return }
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    fileprivate func utteranceEnded(_ utterance: AVSpeechUtterance) {
        if utterance === currentUtterance { currentUtterance = nil }
        deactivateSessionIfIdle()
    }

    fileprivate func playerEnded(_ ended: AVAudioPlayer) {
        if ended === player { player = nil }
        deactivateSessionIfIdle()
    }
}

extension PronunciationService: AVSpeechSynthesizerDelegate {
    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in self.utteranceEnded(utterance) }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor in self.utteranceEnded(utterance) }
    }
}

extension PronunciationService: AVAudioPlayerDelegate {
    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor in self.playerEnded(player) }
    }

    nonisolated func audioPlayerDecodeErrorDidOccur(_ player: AVAudioPlayer, error: Error?) {
        Task { @MainActor in self.playerEnded(player) }
    }
}
