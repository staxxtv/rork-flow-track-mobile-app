import Foundation
import CryptoKit

nonisolated enum CipherError: Error, Sendable {
    case keyUnavailable
    case sealFailed
}

/// AES-256-GCM encryption for the app's files. The key lives in the Keychain.
/// Encrypted files start with the "FTE1" marker; files without it are legacy plaintext and are read as-is.
final class DataCipher {
    static let magic = Data("FTE1".utf8)
    static let keyAccount = "data-key.v1"

    private let key: SymmetricKey?

    /// False only when the Keychain could not provide a key; the store then keeps files readable rather than lose them.
    var canEncrypt: Bool { key != nil }

    init(key: SymmetricKey?) {
        self.key = key
    }

    convenience init(store: SecureStore) {
        switch store.read(Self.keyAccount) {
        case .success(let data?):
            // A key of the wrong size is corrupt: never replace it, or existing files become unreadable.
            self.init(key: data.count == 32 ? SymmetricKey(data: data) : nil)
        case .success(nil):
            let fresh = SymmetricKey(size: .bits256)
            let raw = fresh.withUnsafeBytes { Data($0) }
            self.init(key: store.set(raw, for: Self.keyAccount) ? fresh : nil)
        case .failure:
            self.init(key: nil)
        }
    }

    static func isEncrypted(_ data: Data) -> Bool {
        data.count > magic.count && data.prefix(magic.count) == magic
    }

    func seal(_ plain: Data) throws -> Data {
        guard let key else { return plain }
        guard let combined = try AES.GCM.seal(plain, using: key).combined else { throw CipherError.sealFailed }
        return Self.magic + combined
    }

    func open(_ data: Data) throws -> Data {
        guard Self.isEncrypted(data) else { return data }
        guard let key else { throw CipherError.keyUnavailable }
        let box = try AES.GCM.SealedBox(combined: Data(data.dropFirst(Self.magic.count)))
        return try AES.GCM.open(box, using: key)
    }
}
