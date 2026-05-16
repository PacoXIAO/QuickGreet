import Foundation
import Security

public protocol APIKeyStoring: Sendable {
    func readAPIKey() throws -> String?
    func saveAPIKey(_ key: String) throws
    func deleteAPIKey() throws
}

public enum APIKeyStoreError: Error {
    case keychainStatus(OSStatus)
    case unexpectedItemData
    case invalidStoredString
}

public final class KeychainAPIKeyStore: APIKeyStoring, Sendable {
    private let service: String
    private let account: String

    public init(service: String = "com.quickgreet.app", account: String = "model-api-key") {
        self.service = service
        self.account = account
    }

    public func readAPIKey() throws -> String? {
        var query = baseQuery()
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne

        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess else { throw APIKeyStoreError.keychainStatus(status) }
        guard let data = result as? Data else { throw APIKeyStoreError.unexpectedItemData }
        guard let string = String(data: data, encoding: .utf8) else {
            throw APIKeyStoreError.invalidStoredString
        }
        return string
    }

    public func saveAPIKey(_ key: String) throws {
        let attributesToUpdate: [String: Any] = [
            kSecValueData as String: Data(key.utf8),
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        ]
        let updateStatus = SecItemUpdate(baseQuery() as CFDictionary, attributesToUpdate as CFDictionary)
        if updateStatus == errSecSuccess { return }
        guard updateStatus == errSecItemNotFound else {
            throw APIKeyStoreError.keychainStatus(updateStatus)
        }

        var query = baseQuery()
        query[kSecValueData as String] = Data(key.utf8)
        query[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        let addStatus = SecItemAdd(query as CFDictionary, nil)
        guard addStatus == errSecSuccess else { throw APIKeyStoreError.keychainStatus(addStatus) }
    }

    public func deleteAPIKey() throws {
        let status = SecItemDelete(baseQuery() as CFDictionary)
        if status == errSecItemNotFound { return }
        guard status == errSecSuccess else { throw APIKeyStoreError.keychainStatus(status) }
    }

    private func baseQuery() -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
    }
}
