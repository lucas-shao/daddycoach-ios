import Domain
import Foundation

public struct BindDeviceRequest: Codable, Sendable {
    public var pairingCode: String
    public var deviceId: String
    public var deviceName: String

    public init(pairingCode: String, deviceId: String, deviceName: String) {
        self.pairingCode = pairingCode
        self.deviceId = deviceId
        self.deviceName = deviceName
    }
}

public struct BindDeviceResponse: Codable, Sendable {
    public var deviceToken: String
    public var deviceBindingId: String
    public var familyId: String
    public var childId: String
}

public struct FamilyDTO: Codable, Sendable {
    public var name: String
    public var timezone: String
    public var privacyConfirmedAt: String?
    public var settingsVersion: Int
}

public struct ChildDTO: Codable, Sendable {
    public var id: String
    public var nickname: String
    public var grade: Int
    public var englishAccent: String
    public var mathScope: String
}

public struct DadAvatarDTO: Codable, Sendable {
    public var id: String
    public var mediaId: String
    public var version: Int?

    public init(id: String, mediaId: String, version: Int? = nil) {
        self.id = id
        self.mediaId = mediaId
        self.version = version
    }
}

public struct DadPhotoDTO: Codable, Sendable {
    public var id: String
    public var mediaId: String
    public var scene: String
    public var expression: String?
    public var displayOrder: Int?
    public var isActive: Bool?
    public var version: Int?

    public init(
        id: String,
        mediaId: String,
        scene: String,
        expression: String? = nil,
        displayOrder: Int? = nil,
        isActive: Bool? = nil,
        version: Int? = nil
    ) {
        self.id = id
        self.mediaId = mediaId
        self.scene = scene
        self.expression = expression
        self.displayOrder = displayOrder
        self.isActive = isActive
        self.version = version
    }
}

public struct FeaturesDTO: Codable, Sendable {
    public var whisperDeployed: Bool
    public var dadNoteTranscriptionAvailable: Bool
}

public struct BootstrapDTO: Codable, Sendable {
    public var serverBusinessDate: BusinessDate
    public var family: FamilyDTO
    public var child: ChildDTO
    public var dadAvatar: DadAvatarDTO?
    public var dadPhotos: [DadPhotoDTO]
    public var encouragementClipsByScene: [String: [String]]
    public var activityTypesVersion: Int
    public var assetsVersion: Int
    public var features: FeaturesDTO

    public init(
        serverBusinessDate: BusinessDate,
        family: FamilyDTO,
        child: ChildDTO,
        dadAvatar: DadAvatarDTO?,
        dadPhotos: [DadPhotoDTO],
        encouragementClipsByScene: [String: [String]],
        activityTypesVersion: Int,
        assetsVersion: Int,
        features: FeaturesDTO
    ) {
        self.serverBusinessDate = serverBusinessDate
        self.family = family
        self.child = child
        self.dadAvatar = dadAvatar
        self.dadPhotos = dadPhotos
        self.encouragementClipsByScene = encouragementClipsByScene
        self.activityTypesVersion = activityTypesVersion
        self.assetsVersion = assetsVersion
        self.features = features
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        serverBusinessDate = try container.decode(BusinessDate.self, forKey: .serverBusinessDate)
        family = try container.decode(FamilyDTO.self, forKey: .family)
        child = try container.decode(ChildDTO.self, forKey: .child)
        dadAvatar = try container.decodeIfPresent(DadAvatarDTO.self, forKey: .dadAvatar)
        dadPhotos = try container.decodeIfPresent([DadPhotoDTO].self, forKey: .dadPhotos) ?? []
        encouragementClipsByScene = try container.decodeIfPresent([String: [String]].self, forKey: .encouragementClipsByScene) ?? [:]
        activityTypesVersion = try container.decode(Int.self, forKey: .activityTypesVersion)
        assetsVersion = try container.decode(Int.self, forKey: .assetsVersion)
        features = try container.decode(FeaturesDTO.self, forKey: .features)
    }
}

public struct ParentVerificationRequest: Codable, Sendable {
    public var passphrase: String
    public init(passphrase: String) { self.passphrase = passphrase }
}

public struct ParentVerificationResponse: Codable, Sendable {
    public var parentVerificationToken: String
    public var expiresAt: String
}

public struct PatchFamilySettingsRequest: Codable, Sendable {
    public var version: Int
    public var nickname: String?
    public var dadAvatarId: String?
    public var dadPhotoIds: [String]?
    public var encouragementClipIdsByScene: [String: [String]]?

    public init(
        version: Int,
        nickname: String? = nil,
        dadAvatarId: String? = nil,
        dadPhotoIds: [String]? = nil,
        encouragementClipIdsByScene: [String: [String]]? = nil
    ) {
        self.version = version
        self.nickname = nickname
        self.dadAvatarId = dadAvatarId
        self.dadPhotoIds = dadPhotoIds
        self.encouragementClipIdsByScene = encouragementClipIdsByScene
    }
}

public struct ReminderSettingsDTO: Codable, Sendable {
    public var enabled: Bool
    public var firstTime: String
    public var secondEnabled: Bool
    public var secondTime: String
    public var timezone: String
    public var version: Int

    public init(
        enabled: Bool,
        firstTime: String,
        secondEnabled: Bool,
        secondTime: String,
        timezone: String,
        version: Int
    ) {
        self.enabled = enabled
        self.firstTime = firstTime
        self.secondEnabled = secondEnabled
        self.secondTime = secondTime
        self.timezone = timezone
        self.version = version
    }
}

public struct HealthDTO: Codable, Sendable {
    public var status: String
}

public struct DeviceBindingInfoDTO: Codable, Sendable, Hashable {
    public var id: String
    public var deviceName: String
    public var boundAt: String?
    public var lastSeenAt: String?
    public var revokedAt: String?
}
