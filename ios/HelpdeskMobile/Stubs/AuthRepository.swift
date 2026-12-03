import Foundation

// Stand-ins for the shared module's types until Shared.xcframework is linked (phase I2).

struct User: Sendable, Equatable {
    let name: String
    let email: String
}

struct SiteProfile: Sendable, Identifiable, Equatable {
    let id: String
    let siteUrl: String
    let userName: String
}

enum NetworkError: Error, Sendable {
    case unauthorized
    case timeout
    case noInternet
    case apiError(message: String)
    case unknown(cause: String?)
}

protocol AuthRepository: AnyObject, Sendable {
    func validateCredentials(siteUrl: String, apiKey: String, apiSecret: String) async -> Result<User, NetworkError>
    func discoverOAuthClientId(siteUrl: String) async -> String?
    func beginOAuthLogin(siteUrl: String, clientId: String) -> String
    func completeOAuthLogin(code: String, state: String) async -> Result<User, NetworkError>
    func isLoggedIn() -> Bool
    func logout() async
    func otherSites() async -> [SiteProfile]
    func switchSite(profileId: String) async
}

final class StubAuthRepository: AuthRepository, @unchecked Sendable {
    private var signedIn = false

    func validateCredentials(siteUrl: String, apiKey: String, apiSecret: String) async -> Result<User, NetworkError> {
        try? await Task.sleep(for: .milliseconds(600))
        signedIn = true
        return .success(User(name: "Priya Nair", email: "priya.nair@example.com"))
    }

    func discoverOAuthClientId(siteUrl: String) async -> String? {
        siteUrl.contains("frappe.cloud") ? "stub-client-id" : nil
    }

    func beginOAuthLogin(siteUrl: String, clientId: String) -> String {
        "\(siteUrl)/api/method/frappe.integrations.oauth2.authorize?client_id=\(clientId)&redirect_uri=helpdesk://oauth/callback"
    }

    func completeOAuthLogin(code: String, state: String) async -> Result<User, NetworkError> {
        signedIn = true
        return .success(User(name: "Priya Nair", email: "priya.nair@example.com"))
    }

    func isLoggedIn() -> Bool { signedIn }

    func logout() async { signedIn = false }

    func otherSites() async -> [SiteProfile] { [] }

    func switchSite(profileId: String) async {}
}
