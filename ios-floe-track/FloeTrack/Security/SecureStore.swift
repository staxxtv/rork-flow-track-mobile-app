import Foundation
import Security

nonisolated struct SecureStoreError: Error, Sendable {
    let status: OSStatus
}

/// Small key-value store for secrets. The app uses the iOS Keychain; tests use memory.
protocol SecureStore: AnyObject {
    /// `.success(nil)` means the item does not exist; `.failure` means the store could not be read.
    func read(_ key: String) -> Result<Data?, SecureStoreError>
    @discardableResult func set(_ data: Data, for key: String) -> Bool
    func remove(_ key: String)
    func removeAll()
}

extension SecureStore {
    func value(_ key: String) -> Data? {
        if case .success(let d) = read(key) { return d }
        return nil
    }

    func decode<T: Decodable>(_ type: T.Type, _ key: String) -> T? {
        guard let d = value(key) else { return nil }
        return try? JSONDecoder().decode(T.self, from: d)
    }

    @discardableResult func encode<T: Encodable>(_ value: T, for key: String) -> Bool {
        guard let d = try? JSONEncoder().encode(value) else { return false }
        return set(d, for: key)
    }
}

/// Generic-password Keychain items under one service.
/// Items are readable after the first unlock since boot and are never synced to iCloud Keychain.
/// They are included in encrypted device backups, so a restored phone can still read its data.
final class KeychainStore: SecureStore {
    let service: String

    init(service: String = "app.rork.floetrack.secure") {
        self.service = service
    }

    private func query(_ key: String) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key,
            kSecAttrSynchronizable as String: false,
        ]
    }

    func read(_ key: String) -> Result<Data?, SecureStoreError> {
        var q = query(key)
        q[kSecReturnData as String] = true
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        var out: CFTypeRef?
        let status = SecItemCopyMatching(q as CFDictionary, &out)
        switch status {
        case errSecSuccess: return .success(out as? Data)
        case errSecItemNotFound: return .success(nil)
        default: return .failure(SecureStoreError(status: status))
        }
    }

    @discardableResult
    func set(_ data: Data, for key: String) -> Bool {
        let attrs: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlock,
        ]
        let status = SecItemUpdate(query(key) as CFDictionary, attrs as CFDictionary)
        if status == errSecSuccess { return true }
        guard status == errSecItemNotFound else { return false }
        var q = query(key)
        for (k, v) in attrs { q[k] = v }
        return SecItemAdd(q as CFDictionary, nil) == errSecSuccess
    }

    func remove(_ key: String) {
        SecItemDelete(query(key) as CFDictionary)
    }

    func removeAll() {
        let q: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
        ]
        SecItemDelete(q as CFDictionary)
    }
}

/// In-memory store for tests and previews.
final class MemorySecureStore: SecureStore {
    var items: [String: Data] = [:]
    var failReads = false

    func read(_ key: String) -> Result<Data?, SecureStoreError> {
        if failReads { return .failure(SecureStoreError(status: errSecInteractionNotAllowed)) }
        return .success(items[key])
    }

    @discardableResult
    func set(_ data: Data, for key: String) -> Bool {
        items[key] = data
        return true
    }

    func remove(_ key: String) { items[key] = nil }
    func removeAll() { items.removeAll() }
}
