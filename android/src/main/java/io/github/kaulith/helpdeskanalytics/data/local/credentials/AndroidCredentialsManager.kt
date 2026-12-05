package io.github.kaulith.helpdeskanalytics.data.local.credentials

import android.content.Context
import android.content.SharedPreferences
import android.util.Base64
import com.google.crypto.tink.Aead
import com.google.crypto.tink.KeyTemplates
import com.google.crypto.tink.RegistryConfiguration
import com.google.crypto.tink.aead.AeadConfig
import com.google.crypto.tink.integration.android.AndroidKeysetManager
import io.github.kaulith.helpdeskanalytics.data.local.profiles.ProfileStore
import io.github.kaulith.helpdeskanalytics.util.Constants
import java.io.File
import java.security.KeyStore
import java.util.UUID

fun CredentialsManager(context: Context, aead: Aead, profileStore: ProfileStore): CredentialsManager =
    AndroidCredentialsManager(context, aead, profileStore)

fun CredentialsManager.Companion.keystoreAead(context: Context): Aead {
    AeadConfig.register()
    deleteCredentialsWithoutMasterKey(context)
    return AndroidKeysetManager.Builder()
        .withSharedPref(context, KEYSET_NAME, Constants.CREDENTIALS_KEYSET_PREFERENCES_NAME)
        .withKeyTemplate(KeyTemplates.get("AES256_GCM"))
        .withMasterKeyUri("android-keystore://$MASTER_KEY_ALIAS")
        .build()
        .keysetHandle
        .getPrimitive(RegistryConfiguration.get(), Aead::class.java)
}

/**
 * A phone-to-phone transfer copies the keyset and what it encrypted, but never the Keystore
 * key that unwraps the keyset, so none of it can be read again. It is all deleted and the
 * user signs in again.
 */
private fun deleteCredentialsWithoutMasterKey(context: Context) {
    val keyStore = KeyStore.getInstance(ANDROID_KEYSTORE).apply { load(null) }
    if (keyStore.containsAlias(MASTER_KEY_ALIAS)) return
    val profileStore = ProfileStore(context)
    (profileStore.profileIds() + ProfileStore.FIRST_PROFILE_ID).forEach { profileId ->
        context.deleteSharedPreferences(
            ProfileStore.storageName(Constants.CREDENTIALS_PREFERENCES_NAME, profileId)
        )
        profileStore.remove(profileId)
    }
    context.deleteSharedPreferences(Constants.OAUTH_REQUEST_PREFERENCES_NAME)
    context.deleteSharedPreferences(Constants.CREDENTIALS_KEYSET_PREFERENCES_NAME)
}

private const val KEYSET_NAME = "credentials_keyset"
private const val MASTER_KEY_ALIAS = "helpdesk_credentials_master_key"
private const val ANDROID_KEYSTORE = "AndroidKeyStore"

/** Every profile has a preferences file of its own, encrypted with Tink under a Keystore key. */
class AndroidCredentialsManager(
    private val context: Context,
    private val aead: Aead,
    private val profileStore: ProfileStore
) : CredentialsManager {

    private val prefs: SharedPreferences?
        get() = profileStore.activeProfileId()?.let(::profilePrefs)

    private val oAuthRequestPrefs: SharedPreferences =
        context.getSharedPreferences(Constants.OAUTH_REQUEST_PREFERENCES_NAME, Context.MODE_PRIVATE)

    init {
        deleteOldEncryptedPreferences(context)
        adoptFirstProfile()
    }

    override fun activeProfileId(): String? = profileStore.activeProfileId()

    override fun hasProfile(siteUrl: String): Boolean = profileIdOf(siteUrl) != null

    /** The site of every profile that is signed in, by profile id. */
    override fun signedInSites(): Map<String, String> =
        profileStore.profileIds().mapNotNull { profileId ->
            val prefs = profilePrefs(profileId)
            val isSignedIn = prefs.contains(KEY_ACCESS_TOKEN) ||
                (prefs.contains(KEY_API_KEY) && prefs.contains(KEY_API_SECRET))
            prefs.getDecrypted(KEY_SITE_URL)?.takeIf { isSignedIn }?.let { profileId to it }
        }.toMap()

    /** Signs in to a site with API keys; see [activateProfile] for where they land. */
    override fun saveCredentials(siteUrl: String, apiKey: String, apiSecret: String) {
        activateProfile(siteUrl)
        edit {
            putEncrypted(KEY_SITE_URL, siteUrl.trimEnd('/'))
            putEncrypted(KEY_API_KEY, apiKey)
            putEncrypted(KEY_API_SECRET, apiSecret)
            remove(KEY_ACCESS_TOKEN)
            remove(KEY_REFRESH_TOKEN)
        }
    }

    override fun getSiteUrl(): String? = getString(KEY_SITE_URL)

    override fun getApiKey(): String? = getString(KEY_API_KEY)

    override fun getApiSecret(): String? = getString(KEY_API_SECRET)

    // --- OAuth session ---

    /**
     * Signs in to a site over OAuth; see [activateProfile] for where it lands. The
     * client id stays with the profile because refreshing the session needs it.
     */
    override fun saveOAuthLogin(siteUrl: String, clientId: String, accessToken: String, refreshToken: String?) {
        activateProfile(siteUrl)
        edit {
            putEncrypted(KEY_SITE_URL, siteUrl.trimEnd('/'))
            putEncrypted(KEY_OAUTH_CLIENT_ID, clientId)
            remove(KEY_API_KEY)
            remove(KEY_API_SECRET)
        }
        saveOAuthSession(accessToken, refreshToken)
    }

    override fun saveOAuthSession(
        accessToken: String,
        refreshToken: String?,
        profileId: String?
    ) = edit(profileId) {
        putEncrypted(KEY_ACCESS_TOKEN, accessToken)
        if (refreshToken != null) putEncrypted(KEY_REFRESH_TOKEN, refreshToken)
    }

    override fun getAccessToken(): String? = getString(KEY_ACCESS_TOKEN)

    override fun getRefreshToken(): String? = getString(KEY_REFRESH_TOKEN)

    override fun getOAuthClientId(): String? = getString(KEY_OAUTH_CLIENT_ID)

    override fun clearOAuthSession(profileId: String?) = edit(profileId) {
        remove(KEY_ACCESS_TOKEN)
        remove(KEY_REFRESH_TOKEN)
    }

    /** Signs the profile in use out and keeps the rest of it for signing back in. */
    override fun clearSession() = edit {
        remove(KEY_API_KEY)
        remove(KEY_API_SECRET)
        remove(KEY_ACCESS_TOKEN)
        remove(KEY_REFRESH_TOKEN)
    }

    /**
     * The in-flight authorization request. Held in storage rather than memory because
     * the browser hand-off can outlive the process that started it, and outside any
     * profile because the site has none until the sign-in goes through.
     */
    override fun saveOAuthRequest(request: CredentialsManager.OAuthRequest) {
        oAuthRequestPrefs.edit()
            .putEncrypted(KEY_SITE_URL, request.siteUrl)
            .putEncrypted(KEY_OAUTH_CLIENT_ID, request.clientId)
            .putEncrypted(KEY_OAUTH_STATE, request.state)
            .putEncrypted(KEY_OAUTH_VERIFIER, request.codeVerifier)
            .apply()
    }

    override fun getOAuthRequest(): CredentialsManager.OAuthRequest? {
        val siteUrl = oAuthRequestPrefs.getDecrypted(KEY_SITE_URL)
        val clientId = oAuthRequestPrefs.getDecrypted(KEY_OAUTH_CLIENT_ID)
        val state = oAuthRequestPrefs.getDecrypted(KEY_OAUTH_STATE)
        val codeVerifier = oAuthRequestPrefs.getDecrypted(KEY_OAUTH_VERIFIER)
        if (siteUrl == null || clientId == null || state == null || codeVerifier == null) return null
        return CredentialsManager.OAuthRequest(siteUrl, clientId, state, codeVerifier)
    }

    override fun clearOAuthRequest() {
        oAuthRequestPrefs.edit().clear().apply()
    }

    // --- Per-agent keys (auto-provisioned via the admin key) ---

    override fun saveAgentKeys(email: String, apiKey: String, apiSecret: String) = edit {
        putEncrypted(agentKeyPref(email), apiKey)
        putEncrypted(agentSecretPref(email), apiSecret)
    }

    /**
     * Marks an agent as writing with the app's own signed-in session instead of a
     * minted key, which is how the account the user signed in as writes as itself.
     */
    override fun setAgentUsesLoginSession(email: String) = edit {
        putBoolean(agentLoginSessionPref(email), true)
    }

    override fun getAgentToken(email: String): String? {
        if (prefs?.getBoolean(agentLoginSessionPref(email), false) == true) return getAuthToken()
        val key = getString(agentKeyPref(email)) ?: return null
        val secret = getString(agentSecretPref(email)) ?: return null
        return "token $key:$secret"
    }

    /** The agent the app is currently acting as; null means acting as the admin. */
    override fun setActiveAgentEmail(email: String?) = edit {
        if (email != null) putEncrypted(KEY_ACTIVE_AGENT, email) else remove(KEY_ACTIVE_AGENT)
    }

    override fun getActiveAgentEmail(): String? = getString(KEY_ACTIVE_AGENT)

    /** Removes the profile in use and what it kept; another, when there is one, takes over. */
    override fun removeProfile() {
        val profileId = profileStore.activeProfileId() ?: return
        // Written out before the file goes, or a pending write would bring it back.
        profilePrefs(profileId).edit().clear().commit()
        context.deleteSharedPreferences(profileFileName(profileId))
        profileStore.remove(profileId)
    }

    /** Puts the profile of a site in use, starting one for a site that has none. */
    private fun activateProfile(siteUrl: String) {
        profileStore.activate(profileIdOf(siteUrl) ?: UUID.randomUUID().toString())
    }

    private fun profileIdOf(siteUrl: String): String? {
        val site = siteUrl.trimEnd('/')
        return profileStore.profileIds().firstOrNull {
            profilePrefs(it).getDecrypted(KEY_SITE_URL).equals(site, ignoreCase = true)
        }
    }

    private fun profileFileName(profileId: String) =
        ProfileStore.storageName(Constants.CREDENTIALS_PREFERENCES_NAME, profileId)

    private fun profilePrefs(profileId: String): SharedPreferences =
        context.getSharedPreferences(profileFileName(profileId), Context.MODE_PRIVATE)

    private fun edit(profileId: String? = activeProfileId(), block: SharedPreferences.Editor.() -> Unit) {
        profileId?.let(::profilePrefs)?.edit()?.apply(block)?.apply()
    }

    private fun getString(key: String): String? = prefs?.getDecrypted(key)

    private fun SharedPreferences.getDecrypted(key: String): String? = getString(key, null)?.let {
        String(aead.decrypt(Base64.decode(it, Base64.NO_WRAP), key.toByteArray()))
    }

    private fun SharedPreferences.Editor.putEncrypted(key: String, value: String): SharedPreferences.Editor {
        val encrypted = aead.encrypt(value.toByteArray(), key.toByteArray())
        return putString(key, Base64.encodeToString(encrypted, Base64.NO_WRAP))
    }

    /**
     * 1.1 and earlier kept credentials in EncryptedSharedPreferences, which this app no
     * longer reads. Whatever a phone still holds from then is deleted, with its key, so
     * no secret is left behind; the user signs in again.
     */
    private fun deleteOldEncryptedPreferences(context: Context) {
        if (!File(context.dataDir, "shared_prefs/$OLD_PREFERENCES_NAME.xml").exists()) return
        context.deleteSharedPreferences(OLD_PREFERENCES_NAME)
        KeyStore.getInstance(ANDROID_KEYSTORE).apply { load(null) }.deleteEntry(OLD_MASTER_KEY_ALIAS)
    }

    /** What 1.2 and earlier stored belongs to no profile; it becomes the first, in place. */
    private fun adoptFirstProfile() {
        if (profileStore.profileIds().isNotEmpty()) return
        if (profilePrefs(ProfileStore.FIRST_PROFILE_ID).all.isEmpty()) return
        profileStore.activate(ProfileStore.FIRST_PROFILE_ID)
    }

    private fun agentKeyPref(email: String) = "agent_key_$email"
    private fun agentSecretPref(email: String) = "agent_secret_$email"
    private fun agentLoginSessionPref(email: String) = "agent_login_session_$email"

    companion object {
        private const val OLD_PREFERENCES_NAME = "helpdesk_secure_prefs"
        private const val OLD_MASTER_KEY_ALIAS = "_androidx_security_master_key_"
        private const val KEY_SITE_URL = "site_url"
        private const val KEY_API_KEY = "api_key"
        private const val KEY_API_SECRET = "api_secret"
        private const val KEY_ACTIVE_AGENT = "active_agent_email"
        private const val KEY_ACCESS_TOKEN = "oauth_access_token"
        private const val KEY_REFRESH_TOKEN = "oauth_refresh_token"
        private const val KEY_OAUTH_CLIENT_ID = "oauth_client_id"
        private const val KEY_OAUTH_STATE = "oauth_state"
        private const val KEY_OAUTH_VERIFIER = "oauth_code_verifier"
    }
}
