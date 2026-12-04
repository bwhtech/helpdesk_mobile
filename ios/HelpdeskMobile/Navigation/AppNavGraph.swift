import SwiftUI
@preconcurrency import Shared

struct AppNavGraph: View {
    @Environment(AppDependencies.self) private var dependencies
    @State private var isSignedIn: Bool?
    @State private var isAddingSite = false
    @State private var mainScreenId = UUID()
    @State private var pendingDeepLink: DeepLink?

    var body: some View {
        Group {
            if isSignedIn == true {
                MainScreen(
                    pendingDeepLink: $pendingDeepLink,
                    agentRepository: dependencies.agentRepository,
                    onLogout: { isSignedIn = false },
                    onAddSite: { isAddingSite = true },
                    onSiteChanged: showMain
                )
                .id(mainScreenId)
                .fullScreenCover(isPresented: $isAddingSite) {
                    LoginScreen(
                        authRepository: dependencies.authRepository,
                        agentRepository: { dependencies.agentRepository },
                        onLoginSuccess: showMain,
                        onCancel: { isAddingSite = false }
                    )
                }
            } else if isSignedIn == false {
                LoginScreen(
                    authRepository: dependencies.authRepository,
                    agentRepository: { dependencies.agentRepository },
                    onLoginSuccess: showMain
                )
            }
        }
        .onAppear {
            if isSignedIn == nil { isSignedIn = dependencies.authRepository.isLoggedIn() }
        }
        .onOpenURL { url in
            pendingDeepLink = DeepLink(url: url)
        }
    }

    // Everything on screen belongs to the site that was in use, so none of it is kept.
    private func showMain() {
        isAddingSite = false
        mainScreenId = UUID()
        isSignedIn = true
    }
}
