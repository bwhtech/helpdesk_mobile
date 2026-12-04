package io.github.kaulith.helpdeskanalytics.data.remote

import io.github.kaulith.helpdeskanalytics.util.NetworkError
import io.ktor.client.HttpClient
import io.ktor.client.engine.mock.MockEngine
import io.ktor.client.engine.mock.MockRequestHandler
import io.ktor.client.engine.mock.respond
import io.ktor.client.engine.mock.respondOk
import io.ktor.client.plugins.HttpTimeout
import io.ktor.client.request.get
import io.ktor.http.HttpStatusCode
import kotlinx.coroutines.delay
import kotlinx.coroutines.test.runTest
import kotlinx.io.IOException
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFails

class NetworkErrorsTest {

    private suspend fun errorOf(handler: MockRequestHandler): Exception {
        val client = HttpClient(MockEngine(handler)) {
            expectSuccess = true
            install(HttpTimeout) { requestTimeoutMillis = 100 }
        }
        return assertFails { client.get("https://helpdesk.example.com/api/method/frappe.auth.get_logged_user") }
            .toNetworkError()
    }

    @Test
    fun `a 401 is unauthorized`() = runTest {
        assertEquals(NetworkError.Unauthorized, errorOf { respond("", HttpStatusCode.Unauthorized) })
    }

    @Test
    fun `a 500 is an api error with its status`() = runTest {
        assertEquals(
            NetworkError.ApiError(500, "Internal Server Error"),
            errorOf { respond("", HttpStatusCode.InternalServerError) }
        )
    }

    @Test
    fun `a request past its timeout is a timeout`() = runTest {
        assertEquals(NetworkError.Timeout, errorOf { delay(10_000); respondOk() })
    }

    @Test
    fun `an io failure is no internet`() = runTest {
        assertEquals(NetworkError.NoInternet, errorOf { throw IOException("Network is unreachable") })
    }
}
