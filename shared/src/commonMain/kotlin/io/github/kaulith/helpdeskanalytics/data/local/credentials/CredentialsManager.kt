package io.github.kaulith.helpdeskanalytics.data.local.credentials

/**
 * The credentials of the profile in use. Every profile has a store of its own, so
 * signing out of one site or failing to sign in to another leaves the rest alone.
 */
interface CredentialsManager {

    fun activeProfileId(): String?

    fun hasProfile(siteUrl: String): Boolean

    /** The site of every profile that is signed in, by profile id. */
    fun signedInSites(): Map<String, String>

    /** Signs in to a site with API keys, in the profile of that site. */
    fun saveCredentials(siteUrl: String, apiKey: String, apiSecret: String)

    fun getSiteUrl(): String?

    fun siteBaseUrl(): String? = getSiteUrl()?.let { "$it/" }

    fun getApiKey(): String?

    fun getApiSecret(): String?

    /** The token of the signed-in session, whichever way the user signed in. */
    fun getAuthToken(): String? {
        getAccessToken()?.let { return "Bearer $it" }
        val key = getApiKey() ?: return null
        val secret = getApiSecret() ?: return null
        return "token $key:$secret"
    }

    fun hasCredentials(): Boolean {
        if (getSiteUrl() == null) return false
        return getAccessToken() != null || (getApiKey() != null && getApiSecret() != null)
    }

    /**
     * Signs in to a site over OAuth, in the profile of that site. The client id stays
     * with the profile because refreshing the session needs it.
     */
    fun saveOAuthLogin(siteUrl: String, clientId: String, accessToken: String, refreshToken: String?)

    fun saveOAuthSession(accessToken: String, refreshToken: String?, profileId: String? = activeProfileId())

    fun getAccessToken(): String?

    fun getRefreshToken(): String?

    fun getOAuthClientId(): String?

    fun clearOAuthSession(profileId: String? = activeProfileId())

    /** Signs the profile in use out and keeps the rest of it for signing back in. */
    fun clearSession()

    /**
     * The in-flight authorization request. Held in storage rather than memory because
     * the browser hand-off can outlive the process that started it, and outside any
     * profile because the site has none until the sign-in goes through.
     */
    fun saveOAuthRequest(request: OAuthRequest)

    fun getOAuthRequest(): OAuthRequest?

    fun clearOAuthRequest()

    fun saveAgentKeys(email: String, apiKey: String, apiSecret: String)

    /**
     * Marks an agent as writing with the app's own signed-in session instead of a
     * minted key, which is how the account the user signed in as writes as itself.
     */
    fun setAgentUsesLoginSession(email: String)

    fun hasAgentKeys(email: String): Boolean = getAgentToken(email) != null

    fun getAgentToken(email: String): String?

    /** The agent the app is currently acting as; null means acting as the admin. */
    fun setActiveAgentEmail(email: String?)

    fun getActiveAgentEmail(): String?

    /** Removes the profile in use and what it kept; another, when there is one, takes over. */
    fun removeProfile()

    data class OAuthRequest(
        val siteUrl: String,
        val clientId: String,
        val state: String,
        val codeVerifier: String
    )

    companion object
}
