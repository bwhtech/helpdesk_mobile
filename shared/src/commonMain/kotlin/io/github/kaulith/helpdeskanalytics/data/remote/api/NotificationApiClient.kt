package io.github.kaulith.helpdeskanalytics.data.remote.api

import io.github.kaulith.helpdeskanalytics.data.local.credentials.CredentialsManager
import io.github.kaulith.helpdeskanalytics.data.remote.interceptor.TokenAuthenticator
import io.github.kaulith.helpdeskanalytics.util.Constants
import io.github.kaulith.helpdeskanalytics.util.JvmSynchronized
import io.ktor.client.HttpClient
import io.ktor.client.plugins.api.createClientPlugin
import io.ktor.http.HttpHeaders
import io.ktor.http.parseUrl
import kotlin.concurrent.Volatile

/**
 * Talks to the helpdesk_push app on the Helpdesk site the app is signed in to,
 * where the login key authenticates normally. The one site that is polled from
 * the push bench instead registers there: its key can't authenticate on that
 * bench, so it travels as X-Remote-Token and helpdesk_push echoes it back to the
 * site's get_logged_user to identify the caller. No other site's key leaves it.
 */
class NotificationApiClient(
    private val credentialsManager: CredentialsManager,
    private val oAuthClient: OAuthClient,
    private val httpClient: HttpClient
) {
    @Volatile
    private var cachedService: Pair<String, NotificationApiService>? = null

    val service: NotificationApiService
        @JvmSynchronized get() {
            val baseUrl = pushSiteUrl()
            cachedService?.takeIf { it.first == baseUrl }?.let { return it.second }
            return buildService(baseUrl).also { cachedService = baseUrl to it }
        }

    /**
     * Whether the site this device registers with runs helpdesk_push, or null when
     * the site would not say. Asked of the site itself, because the error a missing
     * app produces differs between Frappe versions and follows the user's language.
     */
    suspend fun hasPushApp(): Boolean? =
        runCatching { PUSH_APP in service.getInstalledApps().message }.getOrNull()

    private fun buildService(baseUrl: String): NotificationApiService {
        val pushAuth = createClientPlugin("PushAuth") {
            onRequest { request, _ ->
                request.headers[HttpHeaders.Accept] = "application/json"
                credentialsManager.getAuthToken()?.let { token ->
                    val header = if (request.url.host.equals(siteHost(), ignoreCase = true)) {
                        TokenAuthenticator.AUTHORIZATION_HEADER
                    } else {
                        TokenAuthenticator.REMOTE_TOKEN_HEADER
                    }
                    request.headers[header] = token
                }
            }
        }
        val client = httpClient.config {
            install(pushAuth)
            install(TokenAuthenticator.plugin(credentialsManager, oAuthClient))
        }
        return KtorNotificationApiService(client, baseUrl)
    }

    private fun pushSiteUrl(): String =
        credentialsManager.siteBaseUrl()
            ?.takeUnless { siteHost().equals(Constants.POLLED_SITE_HOST, ignoreCase = true) }
            ?: Constants.PUSH_BACKEND_URL

    private fun siteHost(): String? = credentialsManager.siteBaseUrl()?.let { parseUrl(it)?.host }

    private companion object {
        const val PUSH_APP = "helpdesk_push"
    }
}
