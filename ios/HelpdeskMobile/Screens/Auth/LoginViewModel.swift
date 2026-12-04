import Foundation
@preconcurrency import Shared
import Observation

@Observable
@MainActor
final class LoginViewModel {
    var siteUrl = "https://support.frappe.io" { didSet { siteUrlError = nil; generalError = nil } }
    var clientId = "" { didSet { clientIdError = nil; generalError = nil } }
    var apiKey = "" { didSet { apiKeyError = nil; generalError = nil } }
    var apiSecret = "" { didSet { apiSecretError = nil; generalError = nil } }
    private(set) var useApiKey = false
    private(set) var needsClientId = false
    private(set) var isLoading = false
    private(set) var siteUrlError: String?
    private(set) var clientIdError: String?
    private(set) var apiKeyError: String?
    private(set) var apiSecretError: String?
    private(set) var generalError: String?
    private(set) var isLoginSuccess = false

    private let authRepository: any AuthRepository
    private let agentRepository: () -> any AgentRepository

    init(authRepository: any AuthRepository, agentRepository: @escaping () -> any AgentRepository) {
        self.authRepository = authRepository
        self.agentRepository = agentRepository
    }

    func toggleApiKeyEntry() {
        useApiKey.toggle()
        siteUrlError = nil
        clientIdError = nil
        apiKeyError = nil
        apiSecretError = nil
        generalError = nil
    }

    /// Resolves the site's client id and returns the authorize URL for the web sign-in session.
    func signIn() async -> URL? {
        guard validateSiteUrl() else { return nil }
        isLoading = true
        generalError = nil

        let site = siteUrl.trimmingCharacters(in: .whitespaces)
        let typedClientId = clientId.trimmingCharacters(in: .whitespaces)
        var resolvedClientId = typedClientId
        if resolvedClientId.isEmpty {
            resolvedClientId = (try? await authRepository.discoverOAuthClientId(siteUrl: site)) ?? ""
        }
        isLoading = false

        guard !resolvedClientId.isEmpty else {
            needsClientId = true
            clientIdError = "This site did not publish a client ID. Enter it manually."
            return nil
        }
        clientId = resolvedClientId
        return URL(string: authRepository.beginOAuthLogin(siteUrl: site, clientId: resolvedClientId))
    }

    func signInWithApiKey() async {
        guard validateApiKeyFields() else { return }
        isLoading = true
        generalError = nil
        let result = try? await authRepository.validateCredentials(
            siteUrl: siteUrl.trimmingCharacters(in: .whitespaces),
            apiKey: apiKey.trimmingCharacters(in: .whitespaces),
            apiSecret: apiSecret.trimmingCharacters(in: .whitespaces)
        )
        await apply(result, unauthorizedMessage: "Invalid API key or secret")
    }

    func completeOAuth(redirect: URL) async {
        let items = URLComponents(url: redirect, resolvingAgainstBaseURL: false)?.queryItems ?? []
        func query(_ name: String) -> String? { items.first { $0.name == name }?.value }

        if let error = query("error") {
            isLoading = false
            generalError = authorizationErrorMessage(error)
            return
        }
        guard let code = query("code"), let state = query("state") else {
            isLoading = false
            generalError = "Sign-in was not completed"
            return
        }
        isLoading = true
        generalError = nil
        await apply(
            try? await authRepository.completeOAuthLogin(code: code, state: state),
            unauthorizedMessage: "The site rejected the sign-in"
        )
    }

    func onSignInSessionFailed(cancelled: Bool) {
        isLoading = false
        generalError = cancelled ? "Sign-in was cancelled" : "Sign-in could not be opened"
    }

    private func apply(_ result: Shared.Result<User>?, unauthorizedMessage: String) async {
        guard let result else {
            isLoading = false
            return
        }
        switch onEnum(of: result) {
        case .success:
            try? await agentRepository().selectLoginUserAsAgent()
            isLoading = false
            isLoginSuccess = true
        case .loading:
            isLoading = false
        case let .error(failure):
            isLoading = false
            generalError = failureMessage(failure.exception, unauthorizedMessage: unauthorizedMessage)
        }
    }

    private func failureMessage(_ exception: KotlinThrowable, unauthorizedMessage: String) -> String {
        guard let error = exception as? NetworkError else {
            return "Connection failed. Verify your site URL and credentials."
        }
        return switch onEnum(of: error) {
        case .unauthorized: unauthorizedMessage
        case .timeout: "Connection timed out. Check your site URL."
        case .noInternet: "No internet connection"
        case let .apiError(apiError): "Server error: \(apiError.message)"
        case let .unknown(unknown): loginFailureMessage(unknown.cause)
        }
    }

    private func loginFailureMessage(_ cause: KotlinThrowable?) -> String {
        guard let cause else { return "Connection failed. Verify your site URL and credentials." }
        let detail = cause.message.flatMap { $0.trimmingCharacters(in: .whitespaces).isEmpty ? nil : $0 }
            ?? String(describing: type(of: cause))
        return "Login failed: \(detail)"
    }

    private func authorizationErrorMessage(_ error: String) -> String {
        switch error {
        case "access_denied": "Sign-in was cancelled"
        case "invalid_client": "The site does not recognise this client ID"
        default: "Sign-in failed: \(error)"
        }
    }

    private func validateSiteUrl() -> Bool {
        let site = siteUrl.trimmingCharacters(in: .whitespaces)
        siteUrlError = if site.isEmpty {
            "Site URL is required"
        } else if !site.hasPrefix("https://") {
            "URL must start with https://"
        } else {
            nil
        }
        return siteUrlError == nil
    }

    private func validateApiKeyFields() -> Bool {
        apiKeyError = apiKey.trimmingCharacters(in: .whitespaces).isEmpty ? "API key is required" : nil
        apiSecretError = apiSecret.trimmingCharacters(in: .whitespaces).isEmpty ? "API secret is required" : nil
        return validateSiteUrl() && apiKeyError == nil && apiSecretError == nil
    }
}
