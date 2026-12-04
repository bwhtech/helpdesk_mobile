import Foundation
import Observation
@preconcurrency import Shared

@Observable
@MainActor
final class SettingsViewModel {
    private(set) var serverUrl = ""
    private(set) var userEmail: String?
    private(set) var userName = ""
    private(set) var userRole = ""
    private(set) var otherSites: [SiteProfile] = []
    var showsLogoutDialog = false
    var showsClearCacheDialog = false

    private let repository: any TicketRepository
    private let authRepository: any AuthRepository

    init(repository: any TicketRepository, authRepository: any AuthRepository, siteUrl: String?) {
        self.repository = repository
        self.authRepository = authRepository
        serverUrl = Self.displayUrl(siteUrl ?? "")
    }

    func loadOtherSites() async {
        let sites = (try? await authRepository.otherSites()) ?? []
        otherSites = sites.map { $0.doCopy(id: $0.id, siteUrl: Self.displayUrl($0.siteUrl), userEmail: $0.userEmail) }
    }

    func observeUser() async {
        for await result in repository.getCurrentUser() {
            guard case let .success(success) = onEnum(of: result), let user = success.data else { continue }
            userName = user.fullName ?? user.email
            userEmail = user.email
            userRole = user.roles.first { $0.hasPrefix("HD") } ?? user.roles.first ?? ""
        }
    }

    func clearCache() async {
        _ = try? await repository.clearCache()
        showsClearCacheDialog = false
    }

    func logout(onSiteChanged: () -> Void, onLogout: () -> Void) async {
        _ = try? await repository.clearCache()
        try? await authRepository.logout()
        showsLogoutDialog = false
        if authRepository.isLoggedIn() { onSiteChanged() } else { onLogout() }
    }

    func switchSite(profileId: String, onSiteChanged: () -> Void) async {
        try? await authRepository.switchSite(profileId: profileId)
        onSiteChanged()
    }

    private static func displayUrl(_ siteUrl: String) -> String {
        siteUrl.replacing(/^https?:\/\//, with: "")
    }
}
