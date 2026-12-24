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
    public init() {}
    public func loadNickname() -> String? {
        UserDefaults.standard.string(forKey: nicknameKey)
    }
    public func saveNickname(_ nickname: String) {
        UserDefaults.standard.set(nickname, forKey: nicknameKey)
    }
}
