import Foundation

public final class MediaFileStore: @unchecked Sendable {
    public let root: URL

    public init(root: URL? = nil) {
        if let root {
            self.root = root
        } else {
            let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? FileManager.default.temporaryDirectory
            self.root = base.appendingPathComponent("DaddyCoach/Media", isDirectory: true)
        }
        try? FileManager.default.createDirectory(at: self.root, withIntermediateDirectories: true)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        var mutable = self.root
        try? mutable.setResourceValues(values)
    }

    public func save(data: Data, name: String) throws -> String {
        let url = root.appendingPathComponent(name)
        let temp = root.appendingPathComponent(".\(name).tmp")
        try data.write(to: temp, options: .atomic)
        if FileManager.default.fileExists(atPath: url.path) {
            try FileManager.default.removeItem(at: url)
        }
        try FileManager.default.moveItem(at: temp, to: url)
        try FileManager.default.setAttributes(
            [.protectionKey: FileProtectionType.complete],
            ofItemAtPath: url.path
        )
        return name
    }

    public func load(relativePath: String) throws -> Data {
        try Data(contentsOf: root.appendingPathComponent(relativePath))
    }

    public func url(relativePath: String) -> URL {
        root.appendingPathComponent(relativePath)
    }

    public func delete(relativePath: String) {
        try? FileManager.default.removeItem(at: root.appendingPathComponent(relativePath))
    }

    public func playbackCacheName(mediaId: String) -> String {
        "play-\(mediaId).m4a"
    }

    public func cachePlayback(mediaId: String, data: Data) throws -> URL {
        let name = playbackCacheName(mediaId: mediaId)
        _ = try save(data: data, name: name)
        return url(relativePath: name)
    }

    public func cachedPlaybackURL(mediaId: String) -> URL? {
        let url = url(relativePath: playbackCacheName(mediaId: mediaId))
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    public func cachedPlaybackData(mediaId: String) -> Data? {
        guard let url = cachedPlaybackURL(mediaId: mediaId) else { return nil }
        return try? Data(contentsOf: url)
    }

    public func invalidatePlaybackCache(mediaId: String) {
        delete(relativePath: playbackCacheName(mediaId: mediaId))
    }

    public func cacheImage(mediaId: String, data: Data) throws -> URL {
        let name = "img-\(mediaId).img"
        _ = try save(data: data, name: name)
        return url(relativePath: name)
    }

    public func cachedImageURL(mediaId: String) -> URL? {
        let url = url(relativePath: "img-\(mediaId).img")
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    public func occupancy() -> (bytes: Int, audio: Int, image: Int) {
        let files = (try? FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: [.fileSizeKey], options: [.skipsHiddenFiles])) ?? []
        var bytes = 0
        var audio = 0
        var image = 0
        for file in files {
            let size = (try? file.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
            bytes += size
            let name = file.lastPathComponent.lowercased()
            if name.hasSuffix(".m4a") || name.hasSuffix(".aac") || name.hasSuffix(".mp4") {
                audio += 1
            } else if name.hasSuffix(".jpg") || name.hasSuffix(".jpeg") || name.hasSuffix(".png") || name.hasSuffix(".img") {
                image += 1
            }
        }
        return (bytes, audio, image)
    }

    public func clearMediaCache() {
        let files = (try? FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles])) ?? []
        for file in files {
            try? FileManager.default.removeItem(at: file)
        }
    }
}
