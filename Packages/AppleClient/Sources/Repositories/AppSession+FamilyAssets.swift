import Algorithms
import Domain
import Foundation
import UIKit
import Wire

extension AppSession {
    public func loadDadAvatarImage() async {
        restorePersistedDadAvatar()
        guard let mediaId = FamilyAssetPolicy.avatarMediaId(
            bootstrap?.dadAvatar ?? dadAvatarMediaId.map { DadAvatarDTO(id: $0, mediaId: $0) }
        ) else {
            dadAvatarImage = nil
            return
        }
        dadAvatarImage = await loadPrivateImage(
            mediaId: mediaId,
            maxPointSize: CGFloat(ClientPerformancePolicy.avatarDisplayPoints)
        )
    }

    public func prepareCelebrationPresentation() async {
        if case .checkInCelebration = overlay {
            return
        }
        retainCelebrationPhotoFromCache()
        var photos = bootstrap?.dadPhotos ?? []
        if FamilyAssetPolicy.pbCelebrationPhotos(photos).isEmpty {
            photos = await fetchDadPhotoAssets() ?? photos
        }
        let candidates = FamilyAssetPolicy.celebrationPhotoCandidates(
            celebrationPhoto: celebration?.celebration?.photo,
            dadPhotos: photos,
            lastPhotoId: lastCelebrationPhotoId
        )
        for candidate in candidates {
            if let image = await loadPrivateImage(
                mediaId: candidate.mediaId,
                maxPointSize: CGFloat(ClientPerformancePolicy.celebrationDisplayPoints)
            ) {
                celebrationPhotoImage = image
                lastCelebrationPhotoId = candidate.id
                return
            }
        }
        if let avatarId = FamilyAssetPolicy.avatarMediaId(
            bootstrap?.dadAvatar ?? dadAvatarMediaId.map { DadAvatarDTO(id: $0, mediaId: $0) }
        ),
           let image = await loadPrivateImage(
            mediaId: avatarId,
            maxPointSize: CGFloat(ClientPerformancePolicy.celebrationDisplayPoints)
           ) {
            celebrationPhotoImage = image
            return
        }
        if !ClientPerformancePolicy.shouldKeepCelebrationPhoto(
            currentHasImage: celebrationPhotoImage != nil,
            cachedCandidateAvailable: false,
            switchingToUncachedDifferentPhoto: celebrationPhotoImage != nil
        ) {
            celebrationPhotoImage = nil
        }
    }

    func retainCelebrationPhotoFromCache() {
        let photos = bootstrap?.dadPhotos ?? []
        let candidates = FamilyAssetPolicy.celebrationPhotoCandidates(
            celebrationPhoto: celebration?.celebration?.photo,
            dadPhotos: photos,
            lastPhotoId: lastCelebrationPhotoId
        )
        for candidate in candidates {
            if let cached = dadImageCache[candidate.mediaId] {
                celebrationPhotoImage = cached
                return
            }
        }
        if celebrationPhotoImage == nil, let avatar = dadAvatarImage {
            celebrationPhotoImage = avatar
        }
    }

    func scheduleCelebrationPhotoPrefetch() {
        celebrationPrefetchTask?.cancel()
        celebrationPrefetchTask = Task(priority: .utility) { @MainActor in
            await prefetchCelebrationPhotos()
        }
    }

    func prefetchCelebrationPhotos() async {
        var photos = bootstrap?.dadPhotos ?? []
        if FamilyAssetPolicy.pbCelebrationPhotos(photos).isEmpty {
            photos = await fetchDadPhotoAssets() ?? photos
        }
        let candidates = FamilyAssetPolicy.pbCelebrationPhotos(photos)
        await withTaskGroup(of: Void.self) { group in
            for photo in candidates {
                let mediaId = photo.mediaId
                group.addTask { @MainActor in
                    _ = await self.loadPrivateImage(
                        mediaId: mediaId,
                        maxPointSize: CGFloat(ClientPerformancePolicy.celebrationDisplayPoints)
                    )
                }
            }
        }
    }

    func resolveCelebrationPlaybackMediaId() async -> String? {
        if case .checkInCelebration = overlay {
            return await resolveSceneVoiceMediaId(scene: DadVoiceScene.checkin.rawValue)
        }
        if let preferred = FamilyAssetPolicy.normalizedId(
            celebrationVoiceMediaId ?? celebration?.celebration?.voiceClip?.mediaId
        ) {
            celebrationVoiceMediaId = preferred
            return preferred
        }
        return await resolveSceneVoiceMediaId(scene: DadVoiceScene.pb.rawValue)
    }

    func resolveSceneVoiceMediaId(scene: String) async -> String? {
        let configured = FamilyAssetPolicy.configuredClipIds(
            scene: scene,
            encouragementClipsByScene: bootstrap?.encouragementClipsByScene
        )
        let clips = await fetchDadVoiceClips(scene: scene)
        guard let picked = FamilyAssetPolicy.selectedVoiceClip(
            scene: scene,
            configuredClipIds: configured,
            clips: clips,
            lastClipId: lastVoiceClipIdByScene[scene]
        ) else {
            return nil
        }
        lastVoiceClipIdByScene[scene] = picked.id
        if scene == DadVoiceScene.pb.rawValue {
            celebrationVoiceMediaId = picked.mediaId
        }
        return picked.mediaId
    }

    struct LoadedPlayback: Sendable {
        var data: Data
        var usedCache: Bool
    }

    func loadPlaybackData(mediaId: String) async throws -> Data {
        try await loadPlaybackPayload(mediaId: mediaId).data
    }

    func loadPlaybackPayload(mediaId: String, forceDownload: Bool = false) async throws -> LoadedPlayback {
        if !forceDownload, let cached = files.cachedPlaybackData(mediaId: mediaId) {
            if PlaybackFormatPolicy.isLikelyPlayableCache(cached), audio.canDecode(cached) {
                return LoadedPlayback(data: cached, usedCache: true)
            }
            files.invalidatePlaybackCache(mediaId: mediaId)
        } else if forceDownload {
            files.invalidatePlaybackCache(mediaId: mediaId)
        }
        let data = try await playbackService.downloadPlayback(mediaId: mediaId, deviceToken: currentDeviceToken)
        _ = try? files.cachePlayback(mediaId: mediaId, data: data)
        return LoadedPlayback(data: data, usedCache: false)
    }

    /// 缓存格式不对或解码失败时删掉旧文件，再下载一次。
    func playMediaWithCacheRecovery(mediaId: String) async throws {
        let payload = try await loadPlaybackPayload(mediaId: mediaId)
        do {
            try audio.playData(payload.data)
        } catch {
            guard PlaybackFormatPolicy.shouldRedownloadAfterCacheMissOrFailure(
                usedCache: payload.usedCache,
                playbackSucceeded: false
            ) else {
                throw error
            }
            files.invalidatePlaybackCache(mediaId: mediaId)
            let fresh = try await loadPlaybackPayload(mediaId: mediaId, forceDownload: true)
            try audio.playData(fresh.data)
        }
    }

    func loadPrivateImage(mediaId: String, maxPointSize: CGFloat? = nil) async -> UIImage? {
        if let cached = dadImageCache[mediaId] { return cached }
        if let existing = imageLoadTasks[mediaId] {
            return await existing.value
        }
        let task = Task<UIImage?, Never> { @MainActor in
            await self.performPrivateImageLoad(mediaId: mediaId, maxPointSize: maxPointSize)
        }
        imageLoadTasks[mediaId] = task
        let image = await task.value
        imageLoadTasks[mediaId] = nil
        return image
    }

    private func performPrivateImageLoad(mediaId: String, maxPointSize: CGFloat?) async -> UIImage? {
        if let cached = dadImageCache[mediaId] { return cached }
        let scale = UIScreen.main.scale
        let maxPixel = PrivateImageDecoder.thumbnailMaxPixelSize(requestedPoints: maxPointSize, scale: scale)
        do {
            let data: Data
            if let url = files.cachedImageURL(mediaId: mediaId) {
                data = try await Task.detached(priority: .userInitiated) {
                    try Data(contentsOf: url)
                }.value
            } else {
                if let imageDownloadHandler {
                    data = try await imageDownloadHandler(mediaId)
                } else {
                    data = try await playbackService.downloadPlayback(mediaId: mediaId, deviceToken: currentDeviceToken)
                }
                _ = try? files.cacheImage(mediaId: mediaId, data: data)
            }
            let image = await Task.detached(priority: .userInitiated) {
                PrivateImageDecoder.decodeThumbnail(data: data, maxPixelSize: maxPixel, scale: scale)
            }.value
            guard let image else { return nil }
            dadImageCache[mediaId] = image
            return image
        } catch {
            return nil
        }
    }

    private func fetchDadVoiceClips(scene: String) async -> [DadVoiceClipDTO] {
        do {
            let delivery = try await authorizedClient().send(
                Endpoints.dadVoiceClips(scene: scene),
                idempotencyKey: nil
            )
            if case .finished(let dto) = delivery {
                return dto.items
            }
        } catch {
            return []
        }
        return []
    }

    private func fetchDadPhotoAssets() async -> [DadPhotoDTO]? {
        do {
            let delivery = try await authorizedClient().send(Endpoints.dadPhotoAssets(), idempotencyKey: nil)
            if case .finished(let dto) = delivery {
                return dto.items
            }
        } catch {
            return nil
        }
        return nil
    }
}
