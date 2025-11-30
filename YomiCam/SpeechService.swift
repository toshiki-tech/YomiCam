import AVFoundation
import Foundation
import Combine

final class SpeechService: NSObject, ObservableObject {
    @Published private(set) var isSpeaking = false
    private let synthesizer = AVSpeechSynthesizer()
    private let audioSession = AVAudioSession.sharedInstance()

    override init() {
        super.init()
        synthesizer.delegate = self
    }

    func speak(_ text: String, language: String = "ja-JP", rate: Float, pitch: Float) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        configureAudioSessionIfNeeded()

        let utterance = AVSpeechUtterance(string: trimmed)
        utterance.voice = voice(for: language)
        utterance.rate = clamp(rate, min: AVSpeechUtteranceMinimumSpeechRate, max: AVSpeechUtteranceMaximumSpeechRate)
        utterance.pitchMultiplier = clamp(pitch, min: 0.5, max: 2.0)
        synthesizer.speak(utterance)
    }

    func stop() {
        synthesizer.stopSpeaking(at: .immediate)
        deactivateAudioSession()
    }

    private func configureAudioSessionIfNeeded() {
        do {
            if audioSession.category != .playback || audioSession.mode != .spokenAudio {
                try audioSession.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
            }
            if !audioSession.isOtherAudioPlaying {
                try audioSession.setActive(true, options: [])
            }
        } catch {
            print("Audio session configuration failed: \(error)")
        }
    }

    private func deactivateAudioSession() {
        do {
            try audioSession.setActive(false, options: [.notifyOthersOnDeactivation])
        } catch {
            print("Audio session deactivate failed: \(error)")
        }
    }

    private func voice(for language: String) -> AVSpeechSynthesisVoice? {
        if let preferred = AVSpeechSynthesisVoice(language: language) {
            return preferred
        }
        if let localeVoice = AVSpeechSynthesisVoice(language: Locale.current.identifier) {
            return localeVoice
        }
        return AVSpeechSynthesisVoice(language: "en-US")
    }

    private func clamp(_ value: Float, min: Float, max: Float) -> Float {
        Swift.min(Swift.max(value, min), max)
    }
}

extension SpeechService: AVSpeechSynthesizerDelegate {
    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didStart utterance: AVSpeechUtterance) {
        isSpeaking = true
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        isSpeaking = false
        deactivateAudioSession()
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        isSpeaking = false
        deactivateAudioSession()
    }
}

