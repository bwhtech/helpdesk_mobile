package io.github.kaulith.helpdeskanalytics.data.remote.interceptor

import io.github.kaulith.helpdeskanalytics.data.local.credentials.CredentialsManager
import io.github.kaulith.helpdeskanalytics.data.remote.api.AgentSessionManager
import io.ktor.client.plugins.api.ClientPlugin
import io.ktor.client.plugins.api.createClientPlugin
import io.ktor.http.HttpHeaders
import io.ktor.http.HttpMethod
import io.ktor.http.parseUrl

/** [AuthInterceptor] for the Ktor client: the API token, read or write, to the site's own host only. */
fun siteAuth(agentSessionManager: AgentSessionManager, credentialsManager: CredentialsManager): ClientPlugin<Unit> =
    createClientPlugin("SiteAuth") {
        onRequest { request, _ ->
            if (request.headers.contains(HttpHeaders.Authorization)) return@onRequest
            val siteHost = credentialsManager.siteBaseUrl()?.let { parseUrl(it)?.host }
            if (!request.url.host.equals(siteHost, ignoreCase = true)) return@onRequest

            val isWrite = request.method != HttpMethod.Get && request.method != HttpMethod.Head
            val token = agentSessionManager.tokenForRequest(isWrite) ?: return@onRequest
            request.headers[HttpHeaders.Authorization] = token
            request.headers[HttpHeaders.Accept] = "application/json"
        }
    }

/**
 * The Authorization header for an image the app loads outside the API client, on the same
 * rule: the read token, to the site's own host only.
 */
fun siteImageAuthorization(
    url: String,
    agentSessionManager: AgentSessionManager,
    credentialsManager: CredentialsManager
): String? {
    val siteHost = credentialsManager.siteBaseUrl()?.let { parseUrl(it)?.host }
    if (!parseUrl(url)?.host.equals(siteHost, ignoreCase = true)) return null
    return agentSessionManager.tokenForRequest(isWrite = false)
}
