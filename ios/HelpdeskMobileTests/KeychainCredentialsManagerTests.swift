import Security
import XCTest
@preconcurrency import Shared

final class KeychainCredentialsManagerTests: XCTestCase {
    private let profileStore = ProfileStore(storage: InMemoryProfileStorage())
    private lazy var credentials = KeychainCredentialsManager(profileStore: profileStore)
    private var profileIds: [String] = []

    override func setUp() {
        profileStore.onActiveProfileChanged = { [unowned self] in
            if let profileId = profileStore.activeProfileId() { profileIds.append(profileId) }
        }
    }

    override func tearDown() {
        for profileId in profileIds {
            SecItemDelete(query(service: "helpdesk_credentials_\(profileId)") as CFDictionary)
        }
    }

    func testSavedCredentialsReadBack() {
        credentials.saveCredentials(siteUrl: "https://support.northwind.example.com/", apiKey: "a1b2c3", apiSecret: "d4e5f6")

        XCTAssertEqual(credentials.getSiteUrl(), "https://support.northwind.example.com")
        XCTAssertEqual(credentials.getAuthToken(), "token a1b2c3:d4e5f6")
    }

    func testClearSessionKeepsTheSite() {
        credentials.saveCredentials(siteUrl: "https://support.northwind.example.com", apiKey: "a1b2c3", apiSecret: "d4e5f6")

        credentials.clearSession()

        XCTAssertEqual(credentials.getSiteUrl(), "https://support.northwind.example.com")
        XCTAssertFalse(credentials.hasCredentials())
    }

    func testEachProfileHasItsOwnService() throws {
        credentials.saveCredentials(siteUrl: "https://support.northwind.example.com", apiKey: "a1b2c3", apiSecret: "d4e5f6")
        credentials.saveCredentials(siteUrl: "https://help.contoso.example.com", apiKey: "g7h8i9", apiSecret: "j0k1l2")

        XCTAssertEqual(profileIds.count, 2)
        XCTAssertEqual(try apiKey(service: "helpdesk_credentials_\(profileIds[0])"), "a1b2c3")
        XCTAssertEqual(try apiKey(service: "helpdesk_credentials_\(profileIds[1])"), "g7h8i9")
    }

    func testRemoveProfileClearsItsService() throws {
        credentials.saveCredentials(siteUrl: "https://support.northwind.example.com", apiKey: "a1b2c3", apiSecret: "d4e5f6")
        let profileId = try XCTUnwrap(credentials.activeProfileId())

        credentials.removeProfile()

        XCTAssertEqual(SecItemCopyMatching(query(service: "helpdesk_credentials_\(profileId)") as CFDictionary, nil), errSecItemNotFound)
    }

    private func apiKey(service: String) throws -> String? {
        var item = query(service: service)
        item[kSecAttrAccount as String] = "api_key"
        item[kSecReturnData as String] = true
        var result: CFTypeRef?
        let status = SecItemCopyMatching(item as CFDictionary, &result)
        XCTAssertEqual(status, errSecSuccess)
        return (result as? Data).map { String(decoding: $0, as: UTF8.self) }
    }

    private func query(service: String) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service]
    }
}

private final class InMemoryProfileStorage: NSObject, ProfileStorage {
    private var values: [String: String] = [:]

    func getString(key: String) -> String? { values[key] }

    func putStrings(values: [String: Any]) {
        for (key, value) in values { self.values[key] = value as? String }
    }

    func deleteDatabase(name: String) {}
}
