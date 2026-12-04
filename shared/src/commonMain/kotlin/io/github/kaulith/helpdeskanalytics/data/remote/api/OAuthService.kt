package io.github.kaulith.helpdeskanalytics.data.remote.api

import io.github.kaulith.helpdeskanalytics.data.remote.dto.FrappeMethodResponse
import io.github.kaulith.helpdeskanalytics.data.remote.dto.OAuthClientIdDto
import io.github.kaulith.helpdeskanalytics.data.remote.dto.OAuthTokenDto
import io.github.kaulith.helpdeskanalytics.data.remote.endpoint
import io.github.kaulith.helpdeskanalytics.data.remote.frappeRequest
import io.ktor.client.HttpClient
import io.ktor.client.request.forms.FormDataContent
import io.ktor.client.request.forms.submitForm
import io.ktor.client.request.setBody
import io.ktor.http.HttpMethod
import io.ktor.http.parameters

// The endpoints used before there is a session: token exchange, which carries its
// own credentials, and client discovery. Both run on a client with no auth
// interceptor.
interface OAuthService {

    suspend fun getToken(
        grantType: String,
        clientId: String,
        code: String? = null,
        codeVerifier: String? = null,
        redirectUri: String? = null,
        refreshToken: String? = null
    ): OAuthTokenDto

    suspend fun revokeToken(token: String)

    suspend fun getClientId(): FrappeMethodResponse<OAuthClientIdDto>
}

class KtorOAuthService(
    private val client: HttpClient,
    private val baseUrl: String
) : OAuthService {

    override suspend fun getToken(
        grantType: String,
        clientId: String,
        code: String?,
        codeVerifier: String?,
        redirectUri: String?,
        refreshToken: String?
    ): OAuthTokenDto {
        val form = parameters {
            append("grant_type", grantType)
            append("client_id", clientId)
            code?.let { append("code", it) }
            codeVerifier?.let { append("code_verifier", it) }
            redirectUri?.let { append("redirect_uri", it) }
            refreshToken?.let { append("refresh_token", it) }
        }
        val url = endpoint(baseUrl, "api/method/frappe.integrations.oauth2.get_token")
        return client.frappeRequest(HttpMethod.Post, url) { setBody(FormDataContent(form)) }
    }

    override suspend fun revokeToken(token: String) {
        client.submitForm(
            endpoint(baseUrl, "api/method/frappe.integrations.oauth2.revoke_token").toString(),
            parameters { append("token", token) }
        )
    }

    override suspend fun getClientId(): FrappeMethodResponse<OAuthClientIdDto> =
        client.frappeRequest(HttpMethod.Get, endpoint(baseUrl, "api/method/helpdesk_push.api.get_oauth_client_id"))
}
