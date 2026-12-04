import Foundation
import CommonCrypto
import Security

/// A salted PBKDF2-HMAC-SHA256 verifier. The secret itself is never stored.
nonisolated struct SecretVerifier: Codable, Sendable, Equatable {
    var salt: Data
    var iterations: Int
    var hash: Data
}

nonisolated enum SecretHasher {
    static let defaultIterations = 150_000
    static let pinLength = 4

    static func makeVerifier(_ secret: String, iterations: Int = defaultIterations) -> SecretVerifier? {
        guard let salt = randomBytes(16),
              let hash = pbkdf2(secret, salt: salt, iterations: iterations) else { return nil }
        return SecretVerifier(salt: salt, iterations: iterations, hash: hash)
    }

    static func matches(_ secret: String, _ verifier: SecretVerifier) -> Bool {
        guard let hash = pbkdf2(secret, salt: verifier.salt, iterations: verifier.iterations) else { return false }
        return constantTimeEqual(hash, verifier.hash)
    }

    static func pbkdf2(_ secret: String, salt: Data, iterations: Int, length: Int = 32) -> Data? {
        let password = Array(secret.utf8).map { CChar(bitPattern: $0) }
        guard !password.isEmpty, iterations > 0 else { return nil }
        var derived = [UInt8](repeating: 0, count: length)
        let status = salt.withUnsafeBytes { raw -> Int32 in
            let saltPtr = raw.bindMemory(to: UInt8.self).baseAddress
            return CCKeyDerivationPBKDF(
                CCPBKDFAlgorithm(kCCPBKDF2),
                password, password.count,
                saltPtr, salt.count,
                CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256),
                UInt32(iterations),
                &derived, length
            )
        }
        return status == Int32(kCCSuccess) ? Data(derived) : nil
    }

    static func constantTimeEqual(_ a: Data, _ b: Data) -> Bool {
        guard a.count == b.count else { return false }
        var diff: UInt8 = 0
        for (x, y) in zip(a, b) { diff |= x ^ y }
        return diff == 0
    }

    static func randomBytes(_ count: Int) -> Data? {
        var bytes = [UInt8](repeating: 0, count: count)
        let status = SecRandomCopyBytes(kSecRandomDefault, count, &bytes)
        return status == errSecSuccess ? Data(bytes) : nil
    }

    // MARK: PIN rules

    static func isWellFormedPIN(_ pin: String) -> Bool {
        pin.count == pinLength && pin.allSatisfy { $0.isASCII && $0.isNumber }
    }

    /// Rejects PINs anyone would try first: one repeated digit or a straight run (1234, 9876).
    static func isTooEasy(_ pin: String) -> Bool {
        let digits = pin.compactMap { $0.wholeNumberValue }
        guard digits.count == pinLength else { return true }
        if Set(digits).count == 1 { return true }
        let steps = zip(digits, digits.dropFirst()).map { $1 - $0 }
        return steps.allSatisfy { $0 == 1 } || steps.allSatisfy { $0 == -1 }
    }

    // MARK: Recovery codes

    /// Unambiguous characters (no 0/O, 1/I/L, U): 30 symbols, 16 characters ≈ 78 bits.
    static let recoveryAlphabet: [Character] = Array("ABCDEFGHJKMNPQRSTVWXYZ23456789")

    static func generateRecoveryCode() -> String? {
        var chars: [Character] = []
        var guardCount = 0
        while chars.count < 16 {
            guardCount += 1
            guard guardCount < 50, let bytes = randomBytes(32) else { return nil }
            // 240 is the largest multiple of 30 below 256: rejecting above it avoids modulo bias.
            for b in bytes where b < 240 {
                chars.append(recoveryAlphabet[Int(b) % recoveryAlphabet.count])
                if chars.count == 16 { break }
            }
        }
        return stride(from: 0, to: 16, by: 4)
            .map { String(chars[$0..<$0 + 4]) }
            .joined(separator: "-")
    }

    /// Uppercases and drops dashes, spaces and anything outside the alphabet.
    static func normalizeRecoveryCode(_ s: String) -> String {
        String(s.uppercased().filter { recoveryAlphabet.contains($0) })
    }
}
