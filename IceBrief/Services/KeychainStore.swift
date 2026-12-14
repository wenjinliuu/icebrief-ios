import Foundation
import Security

public protocol SecretStoring: Sendable {
    func get(_ account: String) -> String?
    @discardableResult
    func set(_ value: String, for account: String) -> Bool
    @discardableResult
    func remove(_ account: String) -> Bool
}

public final class KeychainStore: SecretStoring, @unchecked Sendable {
    public static let shared = KeychainStore()
    private let service: String

    public init(service: String = AppConfig.bundleIdentifier) {
        self.service = service
    }

    public func get(_ account: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess, let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    @discardableResult
    public func set(_ value: String, for account: String) -> Bool {
        let data = Data(value.utf8)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        let attributes: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
        ]

        let updateStatus = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        if updateStatus == errSecSuccess {
            return true
        }

        var addQuery = query
        addQuery[kSecValueData as String] = data
        addQuery[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        return SecItemAdd(addQuery as CFDictionary, nil) == errSecSuccess
    }

    @discardableResult
    public func remove(_ account: String) -> Bool {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        let status = SecItemDelete(query as CFDictionary)
        return status == errSecSuccess || status == errSecItemNotFound
    }
}

public enum KeychainKeys {
    // 兼容旧版单 Key 槽（读取时自动迁移到对应多 Key 槽）
    public static let byokProvider = "byok.market.provider"
    public static let byokAPIKey = "byok.market.api_key"
    // Multi-BYOK 独立多数据商 Key 槽（仅存本机 Keychain，绝不上传服务端）
    public static let byokFinnhubKey = "byok.market.finnhub.api_key"
    public static let byokTwelveDataKey = "byok.market.twelvedata.api_key"
    public static let byokMassiveKey = "byok.market.massive.api_key"
    public static let sessionAccessToken = "auth.session.access_token"
    public static let sessionRefreshToken = "auth.session.refresh_token"
    public static let sessionUserJSON = "auth.session.user_json"
}
