package io.github.kaulith.helpdeskanalytics.data.remote.api

import io.github.kaulith.helpdeskanalytics.data.local.credentials.CredentialsManager
import io.github.kaulith.helpdeskanalytics.data.remote.dto.OAuthTokenDto
import io.github.kaulith.helpdeskanalytics.util.JvmSynchronized
import io.github.kaulith.helpdeskanalytics.util.debugLog
import io.ktor.client.HttpClient
import io.ktor.client.plugins.ResponseException
import io.ktor.http.encodeURLParameter
import kotlin.concurrent.Volatile
import kotlin.io.encoding.Base64

/**
 * The authorization-code half of the Frappe OAuth2 flow: builds the authorize URL,
 * trades the returned code for tokens, and refreshes them when they expire.
 */
class OAuthClient(
    private val credentialsManager: CredentialsManager,
    private val httpClient: HttpClient
) {

    @Volatile
    private var cachedService: Pair<String, OAuthService>? = null

    /**
     * Starts a sign-in. The site URL, client id, state and code verifier are stored
     * before the browser opens; the redirect can come back to a fresh process. The
     * profile in use is left as it is until the site hands back a session.
     */
    fun beginAuthorization(siteUrl: String, clientId: String): String {
        val site = siteUrl.trimEnd('/')
        val verifier = randomUrlSafe(VERIFIER_BYTES)
        val state = randomUrlSafe(STATE_BYTES)

        credentialsManager.saveOAuthRequest(CredentialsManager.OAuthRequest(site, clientId, state, verifier))

        val query = listOf(
            "client_id" to clientId,
            "response_type" to "code",
            "scope" to SCOPE,
            "redirect_uri" to REDIRECT_URI,
            "state" to state,
            "code_challenge" to codeChallenge(verifier),
            "code_challenge_method" to "S256"
        ).joinToString("&") { (name, value) -> "$name=${value.encodeURLParameter()}" }
        return "$site/$AUTHORIZE_PATH?$query"
    }

    /**
     * Asks the site for its own client id, which helpdesk_push publishes. Returns
     * null for a site running without it, leaving the user to supply the id.
     */
    suspend fun discoverClientId(siteUrl: String): String? =
        try {
            service(siteUrl.trimEnd('/')).getClientId().message.clientId?.takeIf { it.isNotBlank() }
        } catch (e: Exception) {
            debugLog(TAG, "Client id discovery failed", e)
            null
        }

    suspend fun exchangeCode(siteUrl: String, clientId: String, code: String, codeVerifier: String): OAuthTokenDto =
        service(siteUrl).getToken(
            grantType = "authorization_code",
            clientId = clientId,
            code = code,
            codeVerifier = codeVerifier,
            redirectUri = REDIRECT_URI
        )

    /**
     * Refreshes the stored session and returns the new Authorization value.
     * The new tokens go to the profile the refresh started for, whichever is in use
     * by the time the site answers.
     */
    suspend fun refreshSession(): String? {
        val profileId = credentialsManager.activeProfileId() ?: return null
        val siteUrl = credentialsManager.getSiteUrl() ?: return null
        val clientId = credentialsManager.getOAuthClientId() ?: return null
        val refreshToken = credentialsManager.getRefreshToken() ?: return null
        if (credentialsManager.activeProfileId() != profileId) return null

        return try {
            val token = service(siteUrl).getToken(
                grantType = "refresh_token",
                clientId = clientId,
                refreshToken = refreshToken
            )
            val accessToken = token.accessToken ?: return null
            credentialsManager.saveOAuthSession(
                accessToken = accessToken,
                refreshToken = token.refreshToken ?: refreshToken,
                profileId = profileId
            )
            "Bearer $accessToken"
        } catch (e: ResponseException) {
            // The refresh token itself was rejected, so the session is unrecoverable.
            // A transport failure is not, and must leave it in place to retry.
            if (e.response.status.value in REFRESH_REJECTED) credentialsManager.clearOAuthSession(profileId)
            null
        } catch (e: Exception) {
            debugLog(TAG, "Token refresh failed", e)
            null
        }
    }

    suspend fun revoke(siteUrl: String, accessToken: String) {
        service(siteUrl).revokeToken(accessToken)
    }

    @JvmSynchronized
    private fun service(siteUrl: String): OAuthService {
        val baseUrl = if (siteUrl.endsWith("/")) siteUrl else "$siteUrl/"
        cachedService?.takeIf { it.first == baseUrl }?.let { return it.second }
        return KtorOAuthService(httpClient, baseUrl).also { cachedService = baseUrl to it }
    }

    private fun randomUrlSafe(byteCount: Int): String = secureRandomBytes(byteCount).urlSafeBase64()

    private fun codeChallenge(verifier: String): String = sha256(verifier.encodeToByteArray()).urlSafeBase64()

    private fun ByteArray.urlSafeBase64(): String =
        Base64.UrlSafe.withPadding(Base64.PaddingOption.ABSENT).encode(this)

    companion object {
        const val REDIRECT_URI = "helpdesk://oauth/callback"
        const val REDIRECT_HOST = "oauth"

        private const val TAG = "OAuthClient"
        private const val AUTHORIZE_PATH = "api/method/frappe.integrations.oauth2.authorize"
        private const val SCOPE = "all"
        private const val VERIFIER_BYTES = 48
        private const val STATE_BYTES = 16
        private val REFRESH_REJECTED = setOf(400, 401)
    }
}
