import Algorithms
import Domain
import Foundation
import UIKit
import Wire

extension AppSession {
    public func loadDadAvatarImage() async {
        guard let mediaId = FamilyAssetPolicy.avatarMediaId(
            bootstrap?.dadAvatar ?? dadAvatarMediaId.map { DadAvatarDTO(id: $0, mediaId: $0) }
        ) else {
            dadAvatarImage = nil
            return
        }
        dadAvatarImage = await loadPrivateImage(mediaId: mediaId)
    }

    public func prepareCelebrationPresentation() async {
        celebrationPhotoImage = nil
        if case .checkInCelebration = overlay {
            return
        }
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
            if let image = await loadPrivateImage(mediaId: candidate.mediaId) {
                celebrationPhotoImage = image
                lastCelebrationPhotoId = candidate.id
                return
            }
        }
        if let avatarId = FamilyAssetPolicy.avatarMediaId(bootstrap?.dadAvatar),
           let image = await loadPrivateImage(mediaId: avatarId) {
            celebrationPhotoImage = image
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

    func loadPlaybackData(mediaId: String) async throws -> Data {
        if let cached = files.cachedPlaybackURL(mediaId: mediaId) {
            return try Data(contentsOf: cached)
        }
        let data = try await playbackService.downloadPlayback(mediaId: mediaId, deviceToken: currentDeviceToken)
        _ = try? files.cachePlayback(mediaId: mediaId, data: data)
        return data
    }

    func loadPrivateImage(mediaId: String) async -> UIImage? {
        if let cached = dadImageCache[mediaId] { return cached }
        do {
            let data: Data
            if let url = files.cachedImageURL(mediaId: mediaId) {
                data = try Data(contentsOf: url)
            } else {
                data = try await playbackService.downloadPlayback(mediaId: mediaId, deviceToken: currentDeviceToken)
                _ = try? files.cacheImage(mediaId: mediaId, data: data)
            }
            guard let image = UIImage(data: data) else { return nil }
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
