package io.github.kaulith.helpdeskanalytics.data.remote.api

import kotlinx.serialization.json.JsonElement
import io.github.kaulith.helpdeskanalytics.data.remote.dto.FrappeMethodResponse
import io.github.kaulith.helpdeskanalytics.data.remote.dto.NotificationApiResponse
import io.github.kaulith.helpdeskanalytics.data.remote.dto.RegisterDeviceRequest
import io.github.kaulith.helpdeskanalytics.data.remote.dto.UnregisterDeviceRequest
import io.github.kaulith.helpdeskanalytics.data.remote.endpoint
import io.github.kaulith.helpdeskanalytics.data.remote.frappeRequest
import io.github.kaulith.helpdeskanalytics.data.remote.jsonBody
import io.ktor.client.HttpClient
import io.ktor.http.HttpMethod

interface NotificationApiService {

    suspend fun registerDevice(request: RegisterDeviceRequest): NotificationApiResponse

    suspend fun unregisterDevice(request: UnregisterDeviceRequest): NotificationApiResponse

    // Keyed by app name; any signed in user may ask.
    suspend fun getInstalledApps(): FrappeMethodResponse<Map<String, JsonElement>>
}

class KtorNotificationApiService(
    private val client: HttpClient,
    private val baseUrl: String
) : NotificationApiService {

    override suspend fun registerDevice(request: RegisterDeviceRequest): NotificationApiResponse =
        client.frappeRequest(HttpMethod.Post, endpoint(baseUrl, "api/method/helpdesk_push.api.register_device")) {
            jsonBody(request)
        }

    override suspend fun unregisterDevice(request: UnregisterDeviceRequest): NotificationApiResponse =
        client.frappeRequest(HttpMethod.Post, endpoint(baseUrl, "api/method/helpdesk_push.api.unregister_device")) {
            jsonBody(request)
        }

    override suspend fun getInstalledApps(): FrappeMethodResponse<Map<String, JsonElement>> =
        client.frappeRequest(HttpMethod.Get, endpoint(baseUrl, "api/method/frappe.utils.change_log.get_versions"))
}
