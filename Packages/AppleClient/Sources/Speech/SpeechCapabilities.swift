import AVFoundation
import Foundation
import Speech

public protocol SpeechLeading: AnyObject {
    func speakEnglish(_ text: String, accent: String, slow: Bool)
    func stop()
}

public protocol OnDeviceRecognizing: AnyObject {
    func isOnDeviceAvailable(locale: String) -> Bool
    func recognizeFile(url: URL, locale: String) async throws -> String
}

public final class SystemSpeechLeader: NSObject, SpeechLeading, AVSpeechSynthesizerDelegate {
    private let synthesizer = AVSpeechSynthesizer()

    public override init() {
        super.init()
        synthesizer.delegate = self
    }

    public func speakEnglish(_ text: String, accent: String, slow: Bool) {
        stop()
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = preferredVoice(accent: accent)
        utterance.rate = slow ? 0.4 : AVSpeechUtteranceDefaultSpeechRate
        utterance.pitchMultiplier = 1
        synthesizer.speak(utterance)
    }

    public func stop() {
        synthesizer.stopSpeaking(at: .immediate)
    }

    public func preferredVoice(accent: String) -> AVSpeechSynthesisVoice? {
        let voices = AVSpeechSynthesisVoice.speechVoices().filter { $0.language == accent }
        if let premium = voices.first(where: { $0.quality == .premium }) { return premium }
        if let enhanced = voices.first(where: { $0.quality == .enhanced }) { return enhanced }
        return AVSpeechSynthesisVoice(language: accent) ?? voices.first
    }
}

public final class SystemOnDeviceRecognizer: OnDeviceRecognizing {
    public init() {}

    public func isOnDeviceAvailable(locale: String) -> Bool {
        guard let recognizer = SFSpeechRecognizer(locale: Locale(identifier: locale)) else { return false }
        return recognizer.isAvailable && recognizer.supportsOnDeviceRecognition
    }

    public func recognizeFile(url: URL, locale: String) async throws -> String {
        guard let recognizer = SFSpeechRecognizer(locale: Locale(identifier: locale)),
              recognizer.supportsOnDeviceRecognition
        else {
            throw SpeechError.onDeviceUnavailable
        }
        let request = SFSpeechURLRecognitionRequest(url: url)
        request.requiresOnDeviceRecognition = true
        return try await withCheckedThrowingContinuation { continuation in
            recognizer.recognitionTask(with: request) { result, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }
                if let result, result.isFinal {
                    continuation.resume(returning: result.bestTranscription.formattedString)
                }
            }
        }
    }
}

public enum SpeechError: Error {
    case onDeviceUnavailable
}
