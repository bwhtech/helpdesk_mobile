import Foundation
@preconcurrency import Shared

// Canned sign-in until the shared module ships repository implementations (S5).
final class StubAuthRepository: NSObject, AuthRepository, @unchecked Sendable {
    private var signedIn = false
    private let user = User(email: "priya.nair@example.com", fullName: "Priya Nair", roles: ["Agent"], hasTeamLeadPermission: false)

    func __validateCredentials(siteUrl: String, apiKey: String, apiSecret: String, completionHandler: @escaping (Shared.Result<User>?, (any Error)?) -> Void) {
        signedIn = true
        completionHandler(ResultSuccess(data: user), nil)
    }

    func __discoverOAuthClientId(siteUrl: String, completionHandler: @escaping (String?, (any Error)?) -> Void) {
        completionHandler(siteUrl.contains("frappe.cloud") ? "stub-client-id" : nil, nil)
    }

    func beginOAuthLogin(siteUrl: String, clientId: String) -> String {
        "\(siteUrl)/api/method/frappe.integrations.oauth2.authorize?client_id=\(clientId)&redirect_uri=helpdesk://oauth/callback"
    }

    func __completeOAuthLogin(code: String, state: String, completionHandler: @escaping (Shared.Result<User>?, (any Error)?) -> Void) {
        signedIn = true
        completionHandler(ResultSuccess(data: user), nil)
    }

    func isLoggedIn() -> Bool { signedIn }

    func __logout(completionHandler: @escaping ((any Error)?) -> Void) {
        signedIn = false
        completionHandler(nil)
    }

    func __otherSites(completionHandler: @escaping ([SiteProfile]?, (any Error)?) -> Void) {
        completionHandler([SiteProfile(id: "northwind", siteUrl: "https://northwind.example.com", userEmail: "priya.nair@example.com")], nil)
    }

    func __switchSite(profileId: String, completionHandler: @escaping ((any Error)?) -> Void) {
        completionHandler(nil)
    }
}

// Swift side of the Android app's `util/NetworkError` until that class is exported by the shared module.
enum NetworkError: Error, Sendable {
    case unauthorized
    case timeout
    case noInternet
    case apiError(message: String)
    case unknown(cause: String?)

    init(_ exception: KotlinThrowable) {
        self = .unknown(cause: exception.message)
    }
}
