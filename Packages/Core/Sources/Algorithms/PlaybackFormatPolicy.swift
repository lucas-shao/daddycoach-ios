import Foundation

/// 本地播放缓存的容器识别。只看文件头，不看扩展名。
public enum PlaybackContainer: String, Equatable, Sendable {
    case isoBMFF
    case aacADTS
    case mp3
    case webm
    case unknown
}

public enum PlaybackFormatPolicy {
    /// WebM / Matroska EBML 文件头。坏缓存即使名叫 `.m4a` 也会带这个头。
    public static let webmEBMLHeader = Data([0x1A, 0x45, 0xDF, 0xA3])

    public static func sniff(_ data: Data) -> PlaybackContainer {
        if isWebM(data) { return .webm }
        if isISOBMFF(data) { return .isoBMFF }
        if isAACADTS(data) { return .aacADTS }
        if isMP3(data) { return .mp3 }
        return .unknown
    }

    public static func isWebM(_ data: Data) -> Bool {
        data.count >= 4 && data.prefix(4) == webmEBMLHeader
    }

    /// ISO BMFF（M4A / MP4）：偏移 4 起为 `ftyp`。
    public static func isISOBMFF(_ data: Data) -> Bool {
        guard data.count >= 8 else { return false }
        let start = data.startIndex
        return data[data.index(start, offsetBy: 4)] == 0x66
            && data[data.index(start, offsetBy: 5)] == 0x74
            && data[data.index(start, offsetBy: 6)] == 0x79
            && data[data.index(start, offsetBy: 7)] == 0x70
    }

    public static func isAACADTS(_ data: Data) -> Bool {
        guard data.count >= 2 else { return false }
        let start = data.startIndex
        let b0 = data[start]
        let b1 = data[data.index(after: start)]
        return b0 == 0xFF && (b1 & 0xF6) == 0xF0
    }

    public static func isMP3(_ data: Data) -> Bool {
        if data.count >= 3 {
            let start = data.startIndex
            if data[start] == 0x49, data[data.index(after: start)] == 0x44,
               data[data.index(start, offsetBy: 2)] == 0x33 {
                return true
            }
        }
        guard data.count >= 2 else { return false }
        let start = data.startIndex
        let b0 = data[start]
        let b1 = data[data.index(after: start)]
        return b0 == 0xFF && (b1 & 0xE0) == 0xE0 && (b1 & 0x06) != 0
    }

    /// 缓存内容是否像可播的 AAC/M4A（或其它 AVAudioPlayer 常见容器）。WebM 一律否。
    public static func isLikelyPlayableCache(_ data: Data) -> Bool {
        switch sniff(data) {
        case .isoBMFF, .aacADTS, .mp3:
            return true
        case .webm, .unknown:
            return false
        }
    }

    /// 旧的错误缓存必须能被识别并丢掉，即使文件名仍是 `.m4a`。
    public static func shouldInvalidateCache(_ data: Data) -> Bool {
        data.isEmpty || !isLikelyPlayableCache(data)
    }

    public static func shouldRedownloadAfterCacheMissOrFailure(
        usedCache: Bool,
        playbackSucceeded: Bool
    ) -> Bool {
        usedCache && !playbackSucceeded
    }
}
