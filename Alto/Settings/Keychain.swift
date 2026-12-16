import Foundation
import Security

/// Stockage sécurisé (trousseau iOS) pour la clé API. Jamais dans le code, sur GitHub, ni dans les sauvegardes.
/// - ThisDeviceOnly : la clé ne part ni dans iCloud, ni dans une sauvegarde, ni sur un autre iPhone.
/// - Synchronizable = false : jamais synchronisée par le trousseau iCloud.
enum Keychain {
    static let apiKeyName = "anthropic_api_key"
    private static let service = "ch.monappdereve.alto"

    private static func base(_ key: String) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: service,
         kSecAttrAccount as String: key,
         kSecAttrSynchronizable as String: kCFBooleanFalse as Any]
    }

    @discardableResult
    static func set(_ value: String, for key: String) -> Bool {
        delete(key)
        guard !value.isEmpty else { return true }
        var add = base(key)
        add[kSecValueData as String] = Data(value.utf8)
        // Lisible après le premier déverrouillage (pour Siri dans la poche), jamais ailleurs que sur cet iPhone.
        add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        return SecItemAdd(add as CFDictionary, nil) == errSecSuccess
    }

    static func get(_ key: String) -> String? {
        var q = base(key)
        q[kSecReturnData as String] = true
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        var out: AnyObject?
        guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess,
              let data = out as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func has(_ key: String) -> Bool { get(key) != nil }

    static func delete(_ key: String) {
        SecItemDelete(base(key) as CFDictionary)
    }
}
