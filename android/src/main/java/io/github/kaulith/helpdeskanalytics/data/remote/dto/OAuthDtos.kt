package io.github.kaulith.helpdeskanalytics.data.remote.dto

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable

@Serializable
data class OAuthTokenDto(
    @SerialName("access_token") val accessToken: String?,
    @SerialName("refresh_token") val refreshToken: String?,
    @SerialName("expires_in") val expiresIn: Long?,
    @SerialName("token_type") val tokenType: String?
)

// helpdesk_push publishes the site's OAuth client id so the app does not have to
// ask the user for it. Sites without the app installed have no such endpoint.
@Serializable
data class OAuthClientIdDto(
    @SerialName("client_id") val clientId: String?
)
