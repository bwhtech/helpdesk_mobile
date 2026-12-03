package io.github.kaulith.helpdeskanalytics.data.remote.dto

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable

@Serializable
data class RegisterDeviceRequest(
    @SerialName("device_token") val deviceToken: String,
    @SerialName("agent_email") val agentEmail: String
)

@Serializable
data class UnregisterDeviceRequest(
    @SerialName("device_token") val deviceToken: String
)

@Serializable
data class NotificationApiResponse(
    val message: NotificationResult? = null
)

@Serializable
data class NotificationResult(
    val success: Boolean = false,
    val agent: String? = null
)
