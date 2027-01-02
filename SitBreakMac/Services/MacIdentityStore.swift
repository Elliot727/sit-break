import CryptoKit
import Foundation
import Security
import SitBreakCore

/// Long-lived Mac ID and shared secret. Keychain only.
struct MacIdentityRecord: Equatable, Sendable, Codable {
    var macID: UUID
    var secret: Data
    var secretEpoch: UInt16
}

enum MacIdentityStore {
    private static let service = "com.madebyelliot.SitBreak.pairing"
    private static let account = "mac-identity"

    static func loadOrCreate() -> MacIdentityRecord {
        if let loaded = load() { return loaded }
        let created = MacIdentityRecord(
            macID: UUID(),
            secret: randomSecret(),
            secretEpoch: 1
        )
        save(created)
        return created
    }

    static func rotateSecret(_ current: MacIdentityRecord) -> MacIdentityRecord {
        var next = current
        next.secret = randomSecret()
        next.secretEpoch = current.secretEpoch &+ 1
        if next.secretEpoch == 0 { next.secretEpoch = 1 }
        save(next)
        return next
    }

    private static func randomSecret() -> Data {
        let key = SymmetricKey(size: .bits128)
        return key.withUnsafeBytes { Data($0) }
    }

    private static func load() -> MacIdentityRecord? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        guard status == errSecSuccess, let data = item as? Data else { return nil }
        return try? JSONDecoder().decode(MacIdentityRecord.self, from: data)
    }

    private static func save(_ record: MacIdentityRecord) {
        let data = (try? JSONEncoder().encode(record)) ?? Data()
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        SecItemDelete(query as CFDictionary)
        var add = query
        add[kSecValueData as String] = data
        add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        SecItemAdd(add as CFDictionary, nil)
    }
}
