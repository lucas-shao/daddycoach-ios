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
    func requestAuthorization() async -> Bool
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

public final class SystemOnDeviceRecognizer: NSObject, OnDeviceRecognizing {
    private var audioEngine: AVAudioEngine?
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    public private(set) var liveText: String = ""

    public override init() { super.init() }

    public func isOnDeviceAvailable(locale: String) -> Bool {
        guard let recognizer = SFSpeechRecognizer(locale: Locale(identifier: locale)) else { return false }
        return recognizer.isAvailable && recognizer.supportsOnDeviceRecognition
    }

    public func requestAuthorization() async -> Bool {
        await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status == .authorized)
            }
        }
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

    /// B2：实时听写强制端侧，不生成可上传音频文件。
    public func startLive(locale: String, onPartial: @escaping (String) -> Void) throws {
        stopLive()
        guard let recognizer = SFSpeechRecognizer(locale: Locale(identifier: locale)),
              recognizer.supportsOnDeviceRecognition
        else {
            throw SpeechError.onDeviceUnavailable
        }
        let engine = AVAudioEngine()
        let request = SFSpeechAudioBufferRecognitionRequest()
        request.requiresOnDeviceRecognition = true
        request.shouldReportPartialResults = true
        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
            request.append(buffer)
        }
        engine.prepare()
        try engine.start()
        liveText = ""
        task = recognizer.recognitionTask(with: request) { [weak self] result, _ in
            guard let result else { return }
            let text = result.bestTranscription.formattedString
            self?.liveText = text
            onPartial(text)
        }
        audioEngine = engine
        self.request = request
    }

    public func stopLive() -> String {
        audioEngine?.inputNode.removeTap(onBus: 0)
        audioEngine?.stop()
        request?.endAudio()
        task?.cancel()
        audioEngine = nil
        request = nil
        task = nil
        return liveText
    }
}

public enum SpeechError: Error {
    case onDeviceUnavailable
    case permissionDenied
}
