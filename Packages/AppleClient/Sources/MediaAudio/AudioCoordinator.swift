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

public struct PlaybackProgress: Sendable, Equatable {
    public var current: Double
    public var duration: Double
    public var isPlaying: Bool
    public var mediaId: String?

    public init(current: Double = 0, duration: Double = 0, isPlaying: Bool = false, mediaId: String? = nil) {
        self.current = current
        self.duration = duration
        self.isPlaying = isPlaying
        self.mediaId = mediaId
    }
}

public final class AudioCoordinator: NSObject, AudioSessionControlling, AVAudioRecorderDelegate, AVAudioPlayerDelegate {
    public private(set) var occupancy: AudioOccupancy = .idle
    public private(set) var isInterrupted = false
    private var token = UUID()
    private var recorder: AVAudioRecorder?
    private var player: AVAudioPlayer?
    public private(set) var lastRecordingURL: URL?
    public var onPlaybackFinished: (() -> Void)?
    public var onRecordingFinished: (() -> Void)?
    private var meterTimer: Timer?
    public var onMeter: ((Float, TimeInterval) -> Void)?

    public override init() {
        super.init()
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleInterruption),
            name: AVAudioSession.interruptionNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleRouteChange),
            name: AVAudioSession.routeChangeNotification,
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

    public func micPermissionDenied() -> Bool {
        AVAudioApplication.shared.recordPermission == .denied
    }

    public func beginRecording() throws {
        try stopAll()
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker])
        try session.setActive(true)
        occupancy = .recording
        token = UUID()
    }

    public func startAACRecording(maxDuration: TimeInterval = 30) throws -> URL {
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
        recorder.record(forDuration: maxDuration)
        self.recorder = recorder
        lastRecordingURL = url
        startMetering()
        return url
    }

    public func stopRecording() {
        meterTimer?.invalidate()
        meterTimer = nil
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

    public func beginTTS() throws {
        try stopAll()
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playback, mode: .spokenAudio)
        try session.setActive(true)
        occupancy = .tts
        token = UUID()
    }

    public func beginDadVoice() throws {
        try stopAll()
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playback, mode: .spokenAudio)
        try session.setActive(true)
        occupancy = .dadVoice
        token = UUID()
    }

    public func finishTTS() {
        if occupancy == .tts {
            occupancy = .idle
        }
    }

    public func playLocal(url: URL) throws {
        try beginPlayback()
        player = try AVAudioPlayer(contentsOf: url)
        player?.delegate = self
        player?.prepareToPlay()
        player?.play()
    }

    public func playData(_ data: Data) throws {
        try beginPlayback()
        player = try AVAudioPlayer(data: data)
        player?.delegate = self
        player?.prepareToPlay()
        player?.play()
    }

    /// 只探测能否被 AVAudioPlayer 打开，不占用播放通道。
    public func canDecode(_ data: Data) -> Bool {
        (try? AVAudioPlayer(data: data)) != nil
    }

    public func pausePlayback() {
        player?.pause()
    }

    public func resumePlayback() {
        player?.play()
    }

    public func stopPlayback() {
        player?.stop()
        player = nil
        if occupancy == .playback || occupancy == .dadVoice {
            occupancy = .idle
        }
    }

    public func playbackProgress(mediaId: String?) -> PlaybackProgress {
        PlaybackProgress(
            current: player?.currentTime ?? 0,
            duration: player?.duration ?? 0,
            isPlaying: player?.isPlaying ?? false,
            mediaId: mediaId
        )
    }

    public func release(token: UUID) {
        guard token == self.token else { return }
        try? stopAll()
    }

    public func currentToken() -> UUID { token }

    public func audioRecorderDidFinishRecording(_ recorder: AVAudioRecorder, successfully flag: Bool) {
        meterTimer?.invalidate()
        occupancy = .idle
        onRecordingFinished?()
    }

    public func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        occupancy = .idle
        onPlaybackFinished?()
    }

    private func startMetering() {
        meterTimer?.invalidate()
        meterTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            guard let self, let recorder = self.recorder else { return }
            recorder.updateMeters()
            self.onMeter?(recorder.averagePower(forChannel: 0), recorder.currentTime)
        }
    }

    private func stopAll() throws {
        meterTimer?.invalidate()
        meterTimer = nil
        recorder?.stop()
        player?.stop()
        recorder = nil
        player = nil
        occupancy = .idle
    }

    @objc private func handleInterruption(_ notification: Notification) {
        let typeValue = notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
        let type = typeValue.flatMap(AVAudioSession.InterruptionType.init(rawValue:))
        if type == .ended {
            isInterrupted = false
            return
        }
        isInterrupted = true
        recorder?.stop()
        player?.pause()
        occupancy = .idle
    }

    @objc private func handleRouteChange(_ notification: Notification) {
        guard let info = notification.userInfo,
              let reason = info[AVAudioSessionRouteChangeReasonKey] as? UInt,
              reason == AVAudioSession.RouteChangeReason.oldDeviceUnavailable.rawValue
        else { return }
        player?.pause()
    }
}
