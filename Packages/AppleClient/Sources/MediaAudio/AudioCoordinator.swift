import AVFoundation
import Foundation

public enum AudioOccupancy: String, Sendable {
    case idle, recording, playback, tts, dadVoice
}

public protocol AudioSessionControlling: AnyObject {
    var occupancy: AudioOccupancy { get }
    func beginRecording() throws
    func beginPlayback() throws
    func release(token: UUID)
}

public final class AudioCoordinator: NSObject, AudioSessionControlling, AVAudioRecorderDelegate, AVAudioPlayerDelegate {
    public private(set) var occupancy: AudioOccupancy = .idle
    private var token = UUID()
    private var recorder: AVAudioRecorder?
    private var player: AVAudioPlayer?
    public private(set) var lastRecordingURL: URL?

    public override init() {
        super.init()
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleInterruption),
            name: AVAudioSession.interruptionNotification,
            object: nil
        )
    }

    public func requestMicPermission() async -> Bool {
        await withCheckedContinuation { continuation in
            AVAudioApplication.requestRecordPermission { granted in
                continuation.resume(returning: granted)
            }
        }
    }

    public func beginRecording() throws {
        try stopAll()
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker])
        try session.setActive(true)
        occupancy = .recording
        token = UUID()
    }

    public func startAACRecording() throws -> URL {
        try beginRecording()
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("dc-\(UUID().uuidString).m4a")
        let settings: [String: Any] = [
            AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
            AVSampleRateKey: 44100,
            AVNumberOfChannelsKey: 1,
            AVEncoderBitRateKey: 64000,
            AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue
        ]
        let recorder = try AVAudioRecorder(url: url, settings: settings)
        recorder.delegate = self
        recorder.isMeteringEnabled = true
        recorder.prepareToRecord()
        recorder.record(forDuration: 30)
        self.recorder = recorder
        lastRecordingURL = url
        return url
    }

    public func stopRecording() {
        recorder?.stop()
        recorder = nil
        occupancy = .idle
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    public func beginPlayback() throws {
        try stopAll()
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playback, mode: .spokenAudio)
        try session.setActive(true)
        occupancy = .playback
        token = UUID()
    }

    public func playLocal(url: URL) throws {
        try beginPlayback()
        player = try AVAudioPlayer(contentsOf: url)
        player?.delegate = self
        player?.prepareToPlay()
        player?.play()
    }

    public func release(token: UUID) {
        guard token == self.token else { return }
        try? stopAll()
    }

    public func currentToken() -> UUID { token }

    private func stopAll() throws {
        recorder?.stop()
        player?.stop()
        recorder = nil
        player = nil
        occupancy = .idle
    }

    @objc private func handleInterruption(_ notification: Notification) {
        recorder?.stop()
        player?.pause()
        occupancy = .idle
    }
}
