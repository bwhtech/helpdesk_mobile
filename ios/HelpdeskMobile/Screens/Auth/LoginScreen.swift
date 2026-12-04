import AuthenticationServices
@preconcurrency import Shared
import SwiftUI

private let apiCredentialsGuideUrl = URL(
    string: "https://docs.frappe.io/framework/user/en/guides/integration/rest_api/token_based_authentication"
)!

struct LoginScreen: View {
    let onLoginSuccess: () -> Void
    let onCancel: (() -> Void)?

    @State private var viewModel: LoginViewModel
    @FocusState private var focusedField: Field?
    @Environment(\.appColors) private var colors
    @Environment(\.webAuthenticationSession) private var webAuthenticationSession

    private enum Field { case siteUrl, apiKey, apiSecret, clientId }

    init(
        authRepository: any AuthRepository,
        agentRepository: @escaping () -> any AgentRepository,
        onLoginSuccess: @escaping () -> Void,
        onCancel: (() -> Void)? = nil
    ) {
        _viewModel = State(initialValue: LoginViewModel(authRepository: authRepository, agentRepository: agentRepository))
        self.onLoginSuccess = onLoginSuccess
        self.onCancel = onCancel
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                header
                    .padding(.bottom, Spacing.xl2)
                fields
                if let error = viewModel.generalError {
                    Text(error)
                        .font(.callout)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(colors.onErrorContainer)
                        .frame(maxWidth: .infinity)
                        .padding(Spacing.md)
                        .background(colors.errorContainer, in: .rect(cornerRadius: FrappeRadius.md))
                        .padding(.top, Spacing.md)
                }
                actions
                    .padding(.top, Spacing.xl)
            }
            .padding(.horizontal, Spacing.xl)
            .padding(.vertical, Spacing.xl2)
            .frame(maxWidth: 520)
            .frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(colors.surface)
        .onChange(of: viewModel.isLoginSuccess) { _, success in
            if success { onLoginSuccess() }
        }
    }

    private var header: some View {
        VStack(spacing: Spacing.xs) {
            RoundedRectangle(cornerRadius: FrappeRadius.xl2)
                .fill(FrappePalette.launcherBackground)
                .frame(width: 96, height: 96)
                .overlay {
                    Image(systemName: "headphones")
                        .font(.system(size: 40, weight: .semibold))
                        .foregroundStyle(.white)
                }
                .accessibilityHidden(true)
                .padding(.bottom, Spacing.lg - Spacing.xs)
            Text("Helpdesk")
                .font(.largeTitle.bold())
                .foregroundStyle(colors.onSurface)
            Text("Sign in to your Frappe Helpdesk site")
                .font(.callout)
                .foregroundStyle(colors.onSurfaceVariant)
                .multilineTextAlignment(.center)
        }
    }

    @ViewBuilder
    private var fields: some View {
        VStack(spacing: Spacing.md) {
            LabeledField(label: "Site URL", error: viewModel.siteUrlError) {
                TextField("https://yoursite.frappe.cloud", text: $viewModel.siteUrl)
                    .keyboardType(.URL)
                    .textContentType(.URL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .focused($focusedField, equals: .siteUrl)
                    .submitLabel(.next)
                    .onSubmit { focusedField = viewModel.useApiKey ? .apiKey : (viewModel.needsClientId ? .clientId : nil) }
            }
            if viewModel.useApiKey {
                LabeledField(label: "API Key", error: viewModel.apiKeyError) {
                    TextField("Enter API key", text: $viewModel.apiKey)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .focused($focusedField, equals: .apiKey)
                        .submitLabel(.next)
                        .onSubmit { focusedField = .apiSecret }
                }
                LabeledField(label: "API Secret", error: viewModel.apiSecretError) {
                    SecureField("Enter API secret", text: $viewModel.apiSecret)
                        .textInputAutocapitalization(.never)
                        .focused($focusedField, equals: .apiSecret)
                        .submitLabel(.done)
                        .onSubmit(submit)
                }
            } else if viewModel.needsClientId {
                LabeledField(label: "Client ID", error: viewModel.clientIdError) {
                    TextField("From the site's OAuth Client", text: $viewModel.clientId)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .focused($focusedField, equals: .clientId)
                        .submitLabel(.done)
                        .onSubmit(submit)
                }
            }
        }
    }

    private var actions: some View {
        VStack(spacing: Spacing.sm) {
            Button(action: submit) {
                HStack(spacing: Spacing.sm) {
                    if viewModel.isLoading {
                        ProgressView().tint(colors.onPrimary)
                    }
                    Text("Sign in").font(.headline)
                }
                .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)
            .controlSize(.large)
            .disabled(viewModel.isLoading)

            Button(viewModel.useApiKey ? "Sign in with your account" : "Use an API key instead") {
                viewModel.toggleApiKeyEntry()
            }
            .font(.callout)
            .frame(minHeight: 44)
            .disabled(viewModel.isLoading)

            if let onCancel {
                Button("Cancel", action: onCancel)
                    .font(.callout)
                    .frame(minHeight: 44)
                    .disabled(viewModel.isLoading)
            }

            if viewModel.useApiKey {
                Link("Need help generating API credentials?", destination: apiCredentialsGuideUrl)
                    .font(.footnote)
                    .frame(minHeight: 44)
                    .padding(.top, Spacing.base)
            }
        }
    }

    private func submit() {
        focusedField = nil
        Task {
            if viewModel.useApiKey {
                await viewModel.signInWithApiKey()
            } else if let url = await viewModel.signIn() {
                await authorize(url)
            }
        }
    }

    private func authorize(_ url: URL) async {
        do {
            let redirect = try await webAuthenticationSession.authenticate(
                using: url,
                callback: .customScheme("helpdesk"),
                preferredBrowserSession: .shared,
                additionalHeaderFields: [:]
            )
            await viewModel.completeOAuth(redirect: redirect)
        } catch let error as ASWebAuthenticationSessionError where error.code == .canceledLogin {
            viewModel.onSignInSessionFailed(cancelled: true)
        } catch {
            viewModel.onSignInSessionFailed(cancelled: false)
        }
    }
}

private struct LabeledField<Content: View>: View {
    let label: String
    let error: String?
    @ViewBuilder let content: Content
    @Environment(\.appColors) private var colors

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text(label)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(colors.onSurfaceVariant)
            content
                .padding(.horizontal, Spacing.base)
                .frame(minHeight: 52)
                .background(colors.surfaceContainer, in: .rect(cornerRadius: FrappeRadius.lg))
                .overlay {
                    RoundedRectangle(cornerRadius: FrappeRadius.lg)
                        .strokeBorder(error == nil ? colors.outlineVariant : colors.error)
                }
            if let error {
                Text(error)
                    .font(.footnote)
                    .foregroundStyle(colors.error)
            }
        }
    }
}
