//
//  KeychainStore.swift
//  Voice diary
//
//  Core responsibility: Read/write/delete secrets in the Keychain, synced via iCloud Keychain.

import Foundation
import Security

enum KeychainError: LocalizedError {
    case saveFailed(OSStatus)
    case deleteFailed(OSStatus)

    var errorDescription: String? {
        switch self {
        case .saveFailed(let status):
            return "Couldn't save to Keychain (status: \(status))."
        case .deleteFailed(let status):
            return "Couldn't delete from Keychain (status: \(status))."
        }
    }
}

enum KeychainStore {
    private static let service = "co.uk.cursive.Voice-diary"
    private static let geminiKeyAccount = "gemini-api-key"

    // MARK: - Gemini key (synced via iCloud Keychain)

    static func saveGeminiKey(_ key: String) throws {
        try save(value: key, account: geminiKeyAccount)
    }

    static func loadGeminiKey() -> String? {
        load(account: geminiKeyAccount)
    }

    static func deleteGeminiKey() throws {
        try delete(account: geminiKeyAccount)
    }

    // MARK: - Internals

    private static func save(value: String, account: String) throws {
        let data = Data(value.utf8)

        // Delete any existing item first — SecItemAdd fails with errSecDuplicateItem otherwise.
        let deleteQuery: [CFString: Any] = [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: service,
            kSecAttrAccount: account,
            kSecAttrSynchronizable: kSecAttrSynchronizableAny,
        ]
        SecItemDelete(deleteQuery as CFDictionary)

        let addQuery: [CFString: Any] = [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: service,
            kSecAttrAccount: account,
            kSecAttrSynchronizable: kCFBooleanTrue!,
            kSecAttrAccessible: kSecAttrAccessibleAfterFirstUnlock,
            kSecValueData: data,
        ]

        let status = SecItemAdd(addQuery as CFDictionary, nil)
        guard status == errSecSuccess else {
            throw KeychainError.saveFailed(status)
        }
    }

    private static func load(account: String) -> String? {
        let query: [CFString: Any] = [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: service,
            kSecAttrAccount: account,
            kSecAttrSynchronizable: kSecAttrSynchronizableAny,
            kSecReturnData: kCFBooleanTrue!,
            kSecMatchLimit: kSecMatchLimitOne,
        ]

        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess, let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    private static func delete(account: String) throws {
        let query: [CFString: Any] = [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: service,
            kSecAttrAccount: account,
            kSecAttrSynchronizable: kSecAttrSynchronizableAny,
        ]
        let status = SecItemDelete(query as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw KeychainError.deleteFailed(status)
        }
    }
}
