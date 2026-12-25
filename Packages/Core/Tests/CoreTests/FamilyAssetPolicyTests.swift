import Algorithms
import Domain
import Wire
import XCTest

final class FamilyAssetPolicyTests: XCTestCase {
    func testAvatarUsesConfiguredMediaIdAndFallsBackWhenMissing() {
        XCTAssertEqual(
            FamilyAssetPolicy.avatarMediaId(DadAvatarDTO(id: "a1", mediaId: "media-avatar", version: 1)),
            "media-avatar"
        )
        XCTAssertNil(FamilyAssetPolicy.avatarMediaId(nil))
        XCTAssertNil(FamilyAssetPolicy.avatarMediaId(DadAvatarDTO(id: "a1", mediaId: "  ", version: 1)))
        XCTAssertEqual(FamilyAssetPolicy.defaultAvatarSymbol, "person.crop.circle.fill")
    }

    func testCelebrationPhotoPrefersResponseThenFamilyPbPhotos() {
        let family = [
            photo(id: "p-avatar", mediaId: "m-avatar", scene: "avatar", order: 0),
            photo(id: "p-smile", mediaId: "m-smile", scene: "pb_celebration", order: 1, expression: "smile"),
            photo(id: "p-thumb", mediaId: "m-thumb", scene: "pb_celebration", order: 2, expression: "thumb"),
            photo(id: "p-surprise", mediaId: "m-surprise", scene: "pb_celebration", order: 3, expression: "surprise")
        ]
        let withResponse = FamilyAssetPolicy.celebrationPhotoCandidates(
            celebrationPhoto: CelebrationPhotoDTO(id: "resp", mediaId: "m-resp"),
            dadPhotos: family,
            lastPhotoId: nil
        )
        XCTAssertEqual(withResponse.map(\.mediaId), ["m-resp", "m-smile", "m-thumb", "m-surprise"])

        let fromFamily = FamilyAssetPolicy.celebrationPhotoCandidates(
            celebrationPhoto: nil,
            dadPhotos: family,
            lastPhotoId: nil
        )
        XCTAssertEqual(fromFamily.map(\.id), ["p-smile", "p-thumb", "p-surprise"])
        XCTAssertFalse(fromFamily.contains(where: { $0.mediaId == "m-avatar" }))
    }

    func testCelebrationPhotoRotatesAndSkipsInactiveOrEmpty() {
        let family = [
            photo(id: "p-smile", mediaId: "m-smile", scene: "pb_celebration", order: 1),
            photo(id: "p-thumb", mediaId: "m-thumb", scene: "pb_celebration", order: 2),
            photo(id: "p-off", mediaId: "m-off", scene: "pb_celebration", order: 3, active: false),
            photo(id: "p-blank", mediaId: " ", scene: "pb_celebration", order: 4)
        ]
        let rotated = FamilyAssetPolicy.celebrationPhotoCandidates(
            celebrationPhoto: nil,
            dadPhotos: family,
            lastPhotoId: "p-smile"
        )
        XCTAssertEqual(rotated.map(\.id), ["p-thumb", "p-smile"])

        let missing = FamilyAssetPolicy.celebrationPhotoCandidates(
            celebrationPhoto: CelebrationPhotoDTO(id: "x", mediaId: ""),
            dadPhotos: [],
            lastPhotoId: nil
        )
        XCTAssertTrue(missing.isEmpty)
    }

    func testCelebrationVoicePrefersResponseClip() {
        let clips = [
            clip(id: "c1", mediaId: "vm1", scene: "pb"),
            clip(id: "c2", mediaId: "vm2", scene: "pb")
        ]
        let picked = FamilyAssetPolicy.celebrationVoiceCandidate(
            celebrationVoice: CelebrationPhotoDTO(id: "resp-clip", mediaId: "resp-media"),
            configuredClipIds: ["c1", "c2"],
            clips: clips,
            lastClipId: nil
        )
        XCTAssertEqual(picked?.id, "resp-clip")
        XCTAssertEqual(picked?.mediaId, "resp-media")
    }

    func testCelebrationVoiceFallsBackToActiveConfiguredPbClips() {
        let clips = [
            clip(id: "c-greet", mediaId: "vm-g", scene: "daily_greeting"),
            clip(id: "c-pb-1", mediaId: "vm-pb-1", scene: "pb"),
            clip(id: "c-pb-2", mediaId: "vm-pb-2", scene: "pb"),
            clip(id: "c-pb-off", mediaId: "vm-off", scene: "pb", active: false),
            clip(id: "c-checkin", mediaId: "vm-ck", scene: "checkin")
        ]
        let first = FamilyAssetPolicy.celebrationVoiceCandidate(
            celebrationVoice: nil,
            configuredClipIds: ["c-pb-1", "c-pb-2", "c-pb-off"],
            clips: clips,
            lastClipId: nil
        )
        XCTAssertEqual(first?.id, "c-pb-1")
        XCTAssertEqual(first?.mediaId, "vm-pb-1")

        let rotated = FamilyAssetPolicy.celebrationVoiceCandidate(
            celebrationVoice: CelebrationPhotoDTO(id: "empty", mediaId: " "),
            configuredClipIds: ["c-pb-1", "c-pb-2"],
            clips: clips,
            lastClipId: "c-pb-1"
        )
        XCTAssertEqual(rotated?.id, "c-pb-2")
    }

    func testMissingVoiceSkipsWithoutUsingOtherScenes() {
        let clips = [
            clip(id: "c-greet", mediaId: "vm-g", scene: "daily_greeting"),
            clip(id: "c-math", mediaId: "vm-m", scene: "math_encourage"),
            clip(id: "c-off", mediaId: "vm-off", scene: "pb", active: false)
        ]
        XCTAssertNil(
            FamilyAssetPolicy.celebrationVoiceCandidate(
                celebrationVoice: nil,
                configuredClipIds: ["c-off"],
                clips: clips,
                lastClipId: nil
            )
        )
        XCTAssertNil(
            FamilyAssetPolicy.selectedVoiceClip(
                scene: DadVoiceScene.pb.rawValue,
                configuredClipIds: [],
                clips: [],
                lastClipId: nil
            )
        )
        XCTAssertNil(
            FamilyAssetPolicy.selectedVoiceClip(
                scene: DadVoiceScene.checkin.rawValue,
                configuredClipIds: ["c-greet"],
                clips: clips,
                lastClipId: nil
            )
        )
    }

    func testSceneVoiceUsesConfiguredIdsWhenPresentOtherwiseAllActive() {
        let clips = [
            clip(id: "ck-1", mediaId: "m1", scene: "checkin"),
            clip(id: "ck-2", mediaId: "m2", scene: "checkin"),
            clip(id: "ck-3", mediaId: "m3", scene: "checkin")
        ]
        let configured = FamilyAssetPolicy.selectedVoiceClip(
            scene: "checkin",
            configuredClipIds: ["ck-2"],
            clips: clips,
            lastClipId: nil
        )
        XCTAssertEqual(configured?.id, "ck-2")

        let allActive = FamilyAssetPolicy.activeClips(
            scene: "checkin",
            configuredClipIds: [],
            clips: clips
        )
        XCTAssertEqual(allActive.map(\.id), ["ck-1", "ck-2", "ck-3"])
    }

    func testBootstrapAndVoiceClipListDecodeContractFields() throws {
        let bootstrapJSON = """
        {
          "serverBusinessDate":"2026-12-24",
          "family":{"name":"我们家","timezone":"Asia/Shanghai","privacyConfirmedAt":null,"settingsVersion":3},
          "child":{"id":"child-1","nickname":"家庭昵称","grade":4,"englishAccent":"en-US","mathScope":"grade4_basic"},
          "dadAvatar":{"id":"avatar-1","mediaId":"media-avatar","version":2},
          "dadPhotos":[
            {"id":"photo-1","mediaId":"media-smile","scene":"pb_celebration","expression":"smile","displayOrder":1}
          ],
          "encouragementClipsByScene":{"daily_greeting":["clip-g1"],"pb":["clip-pb1","clip-pb2"],"checkin":["clip-ck1"]},
          "activityTypesVersion":5,
          "assetsVersion":7,
          "features":{"whisperDeployed":false,"dadNoteTranscriptionAvailable":false}
        }
        """.data(using: .utf8)!
        let bootstrap = try JSONDecoder().decode(BootstrapDTO.self, from: bootstrapJSON)
        XCTAssertEqual(bootstrap.dadAvatar?.mediaId, "media-avatar")
        XCTAssertEqual(bootstrap.dadPhotos.first?.scene, "pb_celebration")
        XCTAssertEqual(bootstrap.encouragementClipsByScene["pb"], ["clip-pb1", "clip-pb2"])

        let missingAssets = """
        {
          "serverBusinessDate":"2026-12-24",
          "family":{"name":"我们家","timezone":"Asia/Shanghai","settingsVersion":1},
          "child":{"id":"child-1","nickname":"家庭昵称","grade":4,"englishAccent":"en-US","mathScope":"grade4_basic"},
          "dadAvatar":null,
          "activityTypesVersion":1,
          "assetsVersion":1,
          "features":{"whisperDeployed":false,"dadNoteTranscriptionAvailable":false}
        }
        """.data(using: .utf8)!
        let sparse = try JSONDecoder().decode(BootstrapDTO.self, from: missingAssets)
        XCTAssertNil(sparse.dadAvatar)
        XCTAssertTrue(sparse.dadPhotos.isEmpty)
        XCTAssertTrue(sparse.encouragementClipsByScene.isEmpty)

        let clipsJSON = """
        {"items":[{"id":"clip-pb1","mediaId":"media-pb1","scene":"pb","durationMs":5200,"source":"recorded","isActive":true,"version":1}],"assetsVersion":7}
        """.data(using: .utf8)!
        let clips = try JSONDecoder().decode(DadVoiceClipsDTO.self, from: clipsJSON)
        XCTAssertEqual(clips.items.first?.mediaId, "media-pb1")
        XCTAssertEqual(clips.items.first?.scene, "pb")
        XCTAssertEqual(clips.items.first?.isActive, true)
    }

    func testCelebrationResponseWithoutPhotoOrVoiceStillDecodes() throws {
        let json = """
        {"eventId":"evt-1","alsoCheckedIn":false}
        """.data(using: .utf8)!
        let dto = try JSONDecoder().decode(CelebrationDTO.self, from: json)
        XCTAssertEqual(dto.eventId, "evt-1")
        XCTAssertNil(dto.photo)
        XCTAssertNil(dto.voiceClip)
        XCTAssertFalse(dto.alsoCheckedIn)
    }

    func testConfiguredClipIdsReadsSceneKey() {
        let map = ["pb": ["clip-pb1", "  "], "checkin": ["clip-ck1"]]
        XCTAssertEqual(FamilyAssetPolicy.configuredClipIds(scene: "pb", encouragementClipsByScene: map), ["clip-pb1"])
        XCTAssertEqual(FamilyAssetPolicy.configuredClipIds(scene: "math_encourage", encouragementClipsByScene: map), [])
        XCTAssertEqual(FamilyAssetPolicy.configuredClipIds(scene: "pb", encouragementClipsByScene: nil), [])
    }

    private func photo(
        id: String,
        mediaId: String,
        scene: String,
        order: Int,
        expression: String? = nil,
        active: Bool? = true
    ) -> DadPhotoDTO {
        DadPhotoDTO(
            id: id,
            mediaId: mediaId,
            scene: scene,
            expression: expression,
            displayOrder: order,
            isActive: active,
            version: 1
        )
    }

    private func clip(
        id: String,
        mediaId: String,
        scene: String,
        active: Bool = true
    ) -> DadVoiceClipDTO {
        DadVoiceClipDTO(
            id: id,
            mediaId: mediaId,
            scene: scene,
            durationMs: 4000,
            source: "recorded",
            isActive: active,
            version: 1
        )
    }
}
