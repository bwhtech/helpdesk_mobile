package io.github.kaulith.helpdeskanalytics.data.remote.api

import io.github.kaulith.helpdeskanalytics.data.local.credentials.CredentialsManager
import io.github.kaulith.helpdeskanalytics.data.remote.interceptor.TokenAuthenticator
import io.github.kaulith.helpdeskanalytics.data.remote.interceptor.siteAuth
import io.ktor.client.HttpClient
import kotlinx.datetime.TimeZone

class FrappeApiServiceProvider(
    private val credentialsManager: CredentialsManager,
    private val agentSessionManager: AgentSessionManager,
    private val oAuthClient: OAuthClient,
    private val httpClient: HttpClient
) : ApiServiceProvider {
    private var cachedBaseUrl: String? = null
    private var cachedService: FrappeApiService? = null

    @Volatile
    private var cachedTimeZone: TimeZone? = null

    @Synchronized
    override fun getService(): FrappeApiService {
        val baseUrl = credentialsManager.siteBaseUrl()
            ?: throw IllegalStateException("No site URL configured")

        if (cachedService != null && cachedBaseUrl == baseUrl) {
            return cachedService!!
        }

        val client = httpClient.config {
            install(siteAuth(agentSessionManager, credentialsManager))
            install(TokenAuthenticator.plugin(credentialsManager, oAuthClient))
        }

        cachedBaseUrl = baseUrl
        cachedService = KtorFrappeApiService(client, baseUrl)
        cachedTimeZone = null
        return cachedService!!
    }

    override fun invalidate() {
        cachedService = null
        cachedBaseUrl = null
        cachedTimeZone = null
    }

    override suspend fun siteTimeZone(): TimeZone {
        cachedTimeZone?.let { return it }
        val service = getService()
        return TimeZone.of(service.getTimeZone().message.timeZone ?: DEFAULT_SITE_TIME_ZONE)
            .also { cachedTimeZone = it }
    }

    override fun siteBaseUrl(): String? = credentialsManager.siteBaseUrl()

    private companion object {
        // Frappe's own fallback in get_system_timezone when System Settings has none.
        const val DEFAULT_SITE_TIME_ZONE = "Asia/Kolkata"
    }
}
