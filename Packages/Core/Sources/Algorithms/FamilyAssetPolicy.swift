import Domain
import Foundation
import Wire

/// 家庭素材选择、场景回退与缺素材跳过。纯逻辑，不访问网络。
public enum FamilyAssetPolicy {
    public static let defaultAvatarSymbol = "person.crop.circle.fill"

    public struct PhotoCandidate: Equatable, Sendable {
        public var id: String
        public var mediaId: String

        public init(id: String, mediaId: String) {
            self.id = id
            self.mediaId = mediaId
        }
    }

    public struct VoiceCandidate: Equatable, Sendable {
        public var id: String
        public var mediaId: String

        public init(id: String, mediaId: String) {
            self.id = id
            self.mediaId = mediaId
        }
    }

    /// 首页头像：有 `dadAvatar.mediaId` 才加载家庭配置图，否则用默认图标。
    public static func avatarMediaId(_ avatar: DadAvatarDTO?) -> String? {
        normalizedId(avatar?.mediaId)
    }

    /// 破纪录照片候选：庆祝响应 `photo` 优先，其后为家庭配置里 `scene = pb_celebration` 的可用照片（已按轮换排好）。
    public static func celebrationPhotoCandidates(
        celebrationPhoto: CelebrationPhotoDTO?,
        dadPhotos: [DadPhotoDTO],
        lastPhotoId: String?
    ) -> [PhotoCandidate] {
        var ordered: [PhotoCandidate] = []
        if let photo = celebrationPhoto, let mediaId = normalizedId(photo.mediaId) {
            ordered.append(PhotoCandidate(id: photo.id, mediaId: mediaId))
        }
        let family = rotated(
            pbCelebrationPhotos(dadPhotos),
            lastId: lastPhotoId,
            id: \.id
        )
        for photo in family {
            if ordered.contains(where: { $0.mediaId == photo.mediaId }) { continue }
            ordered.append(PhotoCandidate(id: photo.id, mediaId: photo.mediaId))
        }
        return ordered
    }

    public static func pbCelebrationPhotos(_ dadPhotos: [DadPhotoDTO]) -> [DadPhotoDTO] {
        dadPhotos
            .filter { photo in
                photo.scene == DadPhotoScene.pbCelebration.rawValue
                    && (photo.isActive ?? true)
                    && normalizedId(photo.mediaId) != nil
            }
            .sorted { lhs, rhs in
                let leftOrder = lhs.displayOrder ?? 0
                let rightOrder = rhs.displayOrder ?? 0
                if leftOrder != rightOrder { return leftOrder < rightOrder }
                return lhs.id < rhs.id
            }
    }

    /// 破纪录语音：庆祝响应 `voiceClip.mediaId` 优先；否则从已启用的 `pb` 语音中轮换一条。没有素材则 `nil`（跳过播放）。
    public static func celebrationVoiceCandidate(
        celebrationVoice: CelebrationPhotoDTO?,
        configuredClipIds: [String],
        clips: [DadVoiceClipDTO],
        lastClipId: String?
    ) -> VoiceCandidate? {
        if let clip = celebrationVoice, let mediaId = normalizedId(clip.mediaId) {
            return VoiceCandidate(id: clip.id, mediaId: mediaId)
        }
        return selectedVoiceClip(
            scene: DadVoiceScene.pb.rawValue,
            configuredClipIds: configuredClipIds,
            clips: clips,
            lastClipId: lastClipId
        )
    }

    /// 按场景取一条已启用语音。`configuredClipIds` 非空时只从家庭配置列出的 clip id 中选。
    public static func selectedVoiceClip(
        scene: String,
        configuredClipIds: [String],
        clips: [DadVoiceClipDTO],
        lastClipId: String?
    ) -> VoiceCandidate? {
        let active = activeClips(scene: scene, configuredClipIds: configuredClipIds, clips: clips)
        guard let picked = rotated(active, lastId: lastClipId, id: \.id).first else { return nil }
        return VoiceCandidate(id: picked.id, mediaId: picked.mediaId)
    }

    public static func activeClips(
        scene: String,
        configuredClipIds: [String],
        clips: [DadVoiceClipDTO]
    ) -> [DadVoiceClipDTO] {
        let configured = Set(configuredClipIds.compactMap(normalizedId))
        return clips
            .filter { clip in
                clip.scene == scene
                    && clip.isActive
                    && normalizedId(clip.mediaId) != nil
                    && (configured.isEmpty || configured.contains(clip.id))
            }
            .sorted { $0.id < $1.id }
    }

    /// 至少两份可用时避免连续重复；只有一份时允许重复。
    public static func rotated<T>(_ items: [T], lastId: String?, id: (T) -> String) -> [T] {
        guard items.count >= 2, let lastId, let index = items.firstIndex(where: { id($0) == lastId }) else {
            return items
        }
        let next = items.index(after: index)
        if next == items.endIndex {
            return Array(items)
        }
        return Array(items[next...]) + Array(items[..<next])
    }

    public static func configuredClipIds(
        scene: String,
        encouragementClipsByScene: [String: [String]]?
    ) -> [String] {
        (encouragementClipsByScene?[scene] ?? []).compactMap(normalizedId)
    }

    public static func normalizedId(_ raw: String?) -> String? {
        guard let raw else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
