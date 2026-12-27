import Domain
import Foundation
import Security

public final class KeychainTokenStore: DeviceTokenStore, @unchecked Sendable {
    private let service = "me.daddycoach.device"
    private let account = "binding"

    public init() {}

    public func load() throws -> DeviceBinding? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess, let data = item as? Data else {
            throw KeychainError.unreadable
        }
        return try JSONDecoder().decode(DeviceBinding.self, from: data)
    }

    public func save(_ binding: DeviceBinding) throws {
        let data = try JSONEncoder().encode(binding)
        try clear()
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
            kSecValueData as String: data
        ]
        let status = SecItemAdd(query as CFDictionary, nil)
        guard status == errSecSuccess else { throw KeychainError.unwritable }
    }

    public func clear() throws {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(query as CFDictionary)
    }
}

public enum KeychainError: Error {
    case unreadable
    case unwritable
}

public final class InMemoryTokenStore: DeviceTokenStore, @unchecked Sendable {
    private var binding: DeviceBinding?
    public init() {}
    public func load() throws -> DeviceBinding? { binding }
    public func save(_ binding: DeviceBinding) throws { self.binding = binding }
    public func clear() throws { binding = nil }
}

public final class UserDefaultsFamilyStore: FamilyConfigStore, @unchecked Sendable {
    private let nicknameKey = "dc.family.nickname"
    private let avatarKey = "dc.family.dadAvatarMediaId"
    private let businessDateKey = "dc.family.lastBusinessDate"
    public init() {}
    public func loadNickname() -> String? {
        UserDefaults.standard.string(forKey: nicknameKey)
    }
    public func saveNickname(_ nickname: String) {
        UserDefaults.standard.set(nickname, forKey: nicknameKey)
    }
    public func loadDadAvatarMediaId() -> String? {
        UserDefaults.standard.string(forKey: avatarKey)
    }
    public func saveDadAvatarMediaId(_ mediaId: String?) {
        if let mediaId, !mediaId.isEmpty {
            UserDefaults.standard.set(mediaId, forKey: avatarKey)
        } else {
            UserDefaults.standard.removeObject(forKey: avatarKey)
        }
    }
    public func loadLastBusinessDateISO() -> String? {
        UserDefaults.standard.string(forKey: businessDateKey)
    }
    public func saveLastBusinessDateISO(_ iso: String?) {
        if let iso, !iso.isEmpty {
            UserDefaults.standard.set(iso, forKey: businessDateKey)
        } else {
            UserDefaults.standard.removeObject(forKey: businessDateKey)
        }
    }
}

public final class MemoryFamilyStore: FamilyConfigStore, @unchecked Sendable {
    private var nickname: String?
    private var avatarMediaId: String?
    private var businessDateISO: String?
    public init(nickname: String? = nil, avatarMediaId: String? = nil, businessDateISO: String? = nil) {
        self.nickname = nickname
        self.avatarMediaId = avatarMediaId
        self.businessDateISO = businessDateISO
    }
    public func loadNickname() -> String? { nickname }
    public func saveNickname(_ nickname: String) { self.nickname = nickname }
    public func loadDadAvatarMediaId() -> String? { avatarMediaId }
    public func saveDadAvatarMediaId(_ mediaId: String?) { avatarMediaId = mediaId }
    public func loadLastBusinessDateISO() -> String? { businessDateISO }
    public func saveLastBusinessDateISO(_ iso: String?) { businessDateISO = iso }
}
