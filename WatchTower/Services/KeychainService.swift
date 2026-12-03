import Foundation
import Security

// Holds the optional GitLab access token in the login Keychain.
@MainActor
enum KeychainService {
    private static let service = "com.notoryx.watchtower"
    private static let account = "gitlab-token"

    // Read once per launch so the Keychain is not asked on every refresh.
    private static var cached: String?
    private static var didLoad = false

    private static var baseQuery: [CFString: Any] {
        [
            kSecClass:       kSecClassGenericPassword,
            kSecAttrService: service,
            kSecAttrAccount: account
        ]
    }

    static func loadGitLabToken() -> String? {
        if didLoad { return cached }
        var query = baseQuery
        query[kSecReturnData] = true
        query[kSecMatchLimit] = kSecMatchLimitOne
        var result: AnyObject?
        if SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
           let data = result as? Data,
           let token = String(data: data, encoding: .utf8),
           !token.isEmpty {
            cached = token
        } else {
            cached = nil
        }
        didLoad = true
        return cached
    }

    @discardableResult
    static func saveGitLabToken(_ token: String) -> Bool {
        SecItemDelete(baseQuery as CFDictionary)
        var query = baseQuery
        query[kSecValueData] = Data(token.utf8)
        let ok = SecItemAdd(query as CFDictionary, nil) == errSecSuccess
        cached = ok ? token : nil
        didLoad = true
        return ok
    }

    static func deleteGitLabToken() {
        SecItemDelete(baseQuery as CFDictionary)
        cached = nil
        didLoad = true
    }
}
