package io.github.kaulith.helpdeskanalytics.data.remote.interceptor

import io.github.kaulith.helpdeskanalytics.data.local.credentials.CredentialsManager
import io.github.kaulith.helpdeskanalytics.data.remote.api.OAuthClient
import io.ktor.client.plugins.api.ClientPlugin
import io.ktor.client.plugins.api.Send
import io.ktor.client.plugins.api.createClientPlugin
import io.ktor.http.HttpStatusCode
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock

/**
 * Refreshes an expired OAuth access token when a request comes back 401 and replays
 * it once. API keys never expire, so a request that carried one is left to fail.
 */
object TokenAuthenticator {

    const val AUTHORIZATION_HEADER = "Authorization"

    // The push bench can't authenticate the data site's token, so it travels
    // under its own header for helpdesk_push to verify against that site.
    const val REMOTE_TOKEN_HEADER = "X-Remote-Token"

    private const val BEARER_PREFIX = "Bearer "
    private val TOKEN_HEADERS = listOf(AUTHORIZATION_HEADER, REMOTE_TOKEN_HEADER)

    fun plugin(credentialsManager: CredentialsManager, oAuthClient: OAuthClient): ClientPlugin<Unit> =
        createClientPlugin("TokenAuthenticator") {
            val profileId = credentialsManager.activeProfileId()
            val refreshLock = Mutex()

            on(Send) { request ->
                val call = proceed(request)
                if (call.response.status != HttpStatusCode.Unauthorized) return@on call
                val tokenHeader = TOKEN_HEADERS.firstOrNull {
                    request.headers[it]?.startsWith(BEARER_PREFIX) == true
                } ?: return@on call
                val failedToken = request.headers[tokenHeader] ?: return@on call
                // The session now held is another site's; it must not be sent to this one.
                if (credentialsManager.activeProfileId() != profileId) return@on call

                val token = refreshLock.withLock {
                    // A parallel request may have refreshed already; reuse that rather than
                    // spending the refresh token a second time.
                    val current = credentialsManager.getAuthToken()
                    if (current != null && current != failedToken) current else oAuthClient.refreshSession()
                } ?: return@on call

                request.headers[tokenHeader] = token
                proceed(request)
            }
        }
}
