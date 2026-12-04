package io.github.kaulith.helpdeskanalytics.data.local.credentials

import io.github.kaulith.helpdeskanalytics.data.local.profiles.ProfileStore
import io.github.kaulith.helpdeskanalytics.util.Constants
import platform.Foundation.NSUUID

/** Every profile has a Keychain service of its own, named as Android names its preferences file. */
class KeychainCredentialsManager(private val profileStore: ProfileStore) : CredentialsManager {

    private val keychain: Keychain?
        get() = profileStore.activeProfileId()?.let(::profileKeychain)

    private val oAuthRequestKeychain = Keychain(Constants.OAUTH_REQUEST_PREFERENCES_NAME)

    override fun activeProfileId(): String? = profileStore.activeProfileId()

    override fun hasProfile(siteUrl: String): Boolean = profileIdOf(siteUrl) != null

    override fun signedInSites(): Map<String, String> =
        profileStore.profileIds().mapNotNull { profileId ->
            val keychain = profileKeychain(profileId)
            val isSignedIn = keychain.contains(KEY_ACCESS_TOKEN) ||
                (keychain.contains(KEY_API_KEY) && keychain.contains(KEY_API_SECRET))
            keychain.get(KEY_SITE_URL)?.takeIf { isSignedIn }?.let { profileId to it }
        }.toMap()

    override fun saveCredentials(siteUrl: String, apiKey: String, apiSecret: String) {
        activateProfile(siteUrl)
        edit {
            set(KEY_SITE_URL, siteUrl.trimEnd('/'))
            set(KEY_API_KEY, apiKey)
            set(KEY_API_SECRET, apiSecret)
            remove(KEY_ACCESS_TOKEN)
            remove(KEY_REFRESH_TOKEN)
        }
    }

    override fun getSiteUrl(): String? = getString(KEY_SITE_URL)

    override fun getApiKey(): String? = getString(KEY_API_KEY)

    override fun getApiSecret(): String? = getString(KEY_API_SECRET)

    override fun saveOAuthLogin(siteUrl: String, clientId: String, accessToken: String, refreshToken: String?) {
        activateProfile(siteUrl)
        edit {
            set(KEY_SITE_URL, siteUrl.trimEnd('/'))
            set(KEY_OAUTH_CLIENT_ID, clientId)
            remove(KEY_API_KEY)
            remove(KEY_API_SECRET)
        }
        saveOAuthSession(accessToken, refreshToken)
    }

    override fun saveOAuthSession(accessToken: String, refreshToken: String?, profileId: String?) = edit(profileId) {
        set(KEY_ACCESS_TOKEN, accessToken)
        if (refreshToken != null) set(KEY_REFRESH_TOKEN, refreshToken)
    }

    override fun getAccessToken(): String? = getString(KEY_ACCESS_TOKEN)

    override fun getRefreshToken(): String? = getString(KEY_REFRESH_TOKEN)

    override fun getOAuthClientId(): String? = getString(KEY_OAUTH_CLIENT_ID)

    override fun clearOAuthSession(profileId: String?) = edit(profileId) {
        remove(KEY_ACCESS_TOKEN)
        remove(KEY_REFRESH_TOKEN)
    }

    override fun clearSession() = edit {
        remove(KEY_API_KEY)
        remove(KEY_API_SECRET)
        remove(KEY_ACCESS_TOKEN)
        remove(KEY_REFRESH_TOKEN)
    }

    override fun saveOAuthRequest(request: CredentialsManager.OAuthRequest) {
        oAuthRequestKeychain.set(KEY_SITE_URL, request.siteUrl)
        oAuthRequestKeychain.set(KEY_OAUTH_CLIENT_ID, request.clientId)
        oAuthRequestKeychain.set(KEY_OAUTH_STATE, request.state)
        oAuthRequestKeychain.set(KEY_OAUTH_VERIFIER, request.codeVerifier)
    }

    override fun getOAuthRequest(): CredentialsManager.OAuthRequest? {
        val siteUrl = oAuthRequestKeychain.get(KEY_SITE_URL)
        val clientId = oAuthRequestKeychain.get(KEY_OAUTH_CLIENT_ID)
        val state = oAuthRequestKeychain.get(KEY_OAUTH_STATE)
        val codeVerifier = oAuthRequestKeychain.get(KEY_OAUTH_VERIFIER)
        if (siteUrl == null || clientId == null || state == null || codeVerifier == null) return null
        return CredentialsManager.OAuthRequest(siteUrl, clientId, state, codeVerifier)
    }

    override fun clearOAuthRequest() {
        oAuthRequestKeychain.clear()
    }

    override fun saveAgentKeys(email: String, apiKey: String, apiSecret: String) = edit {
        set(agentKeyPref(email), apiKey)
        set(agentSecretPref(email), apiSecret)
    }

    override fun setAgentUsesLoginSession(email: String) = edit {
        set(agentLoginSessionPref(email), true.toString())
    }

    override fun getAgentToken(email: String): String? {
        if (keychain?.contains(agentLoginSessionPref(email)) == true) return getAuthToken()
        val key = getString(agentKeyPref(email)) ?: return null
        val secret = getString(agentSecretPref(email)) ?: return null
        return "token $key:$secret"
    }

    override fun setActiveAgentEmail(email: String?) = edit {
        if (email != null) set(KEY_ACTIVE_AGENT, email) else remove(KEY_ACTIVE_AGENT)
    }

    override fun getActiveAgentEmail(): String? = getString(KEY_ACTIVE_AGENT)

    override fun removeProfile() {
        val profileId = profileStore.activeProfileId() ?: return
        profileKeychain(profileId).clear()
        profileStore.remove(profileId)
    }

    private fun activateProfile(siteUrl: String) {
        profileStore.activate(profileIdOf(siteUrl) ?: NSUUID().UUIDString().lowercase())
    }

    private fun profileIdOf(siteUrl: String): String? {
        val site = siteUrl.trimEnd('/')
        return profileStore.profileIds().firstOrNull {
            profileKeychain(it).get(KEY_SITE_URL).equals(site, ignoreCase = true)
        }
    }

    private fun profileKeychain(profileId: String) =
        Keychain(ProfileStore.storageName(Constants.CREDENTIALS_PREFERENCES_NAME, profileId))

    private fun edit(profileId: String? = activeProfileId(), block: Keychain.() -> Unit) {
        profileId?.let(::profileKeychain)?.apply(block)
    }

    private fun getString(key: String): String? = keychain?.get(key)

    private fun agentKeyPref(email: String) = "agent_key_$email"
    private fun agentSecretPref(email: String) = "agent_secret_$email"
    private fun agentLoginSessionPref(email: String) = "agent_login_session_$email"

    private companion object {
        const val KEY_SITE_URL = "site_url"
        const val KEY_API_KEY = "api_key"
        const val KEY_API_SECRET = "api_secret"
        const val KEY_ACTIVE_AGENT = "active_agent_email"
        const val KEY_ACCESS_TOKEN = "oauth_access_token"
        const val KEY_REFRESH_TOKEN = "oauth_refresh_token"
        const val KEY_OAUTH_CLIENT_ID = "oauth_client_id"
        const val KEY_OAUTH_STATE = "oauth_state"
        const val KEY_OAUTH_VERIFIER = "oauth_code_verifier"
    }
}
