package io.github.kaulith.helpdeskanalytics.data.remote.api

import android.app.Application
import androidx.test.core.app.ApplicationProvider
import io.github.kaulith.helpdeskanalytics.data.remote.dto.UpdateTicketRequest
import io.github.kaulith.helpdeskanalytics.data.remote.interceptor.siteImageAuthorization
import io.github.kaulith.helpdeskanalytics.di.apiHttpClient
import io.github.kaulith.helpdeskanalytics.testing.FakeAgentSessionManager
import io.github.kaulith.helpdeskanalytics.testing.credentialsManager
import kotlinx.coroutines.runBlocking
import mockwebserver3.Dispatcher
import mockwebserver3.MockResponse
import mockwebserver3.MockWebServer
import mockwebserver3.RecordedRequest
import okhttp3.HttpUrl
import okhttp3.OkHttpClient
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config

// What Retrofit sent, request for request: the fake site and Frappe key on these.
@RunWith(RobolectricTestRunner::class)
@Config(application = Application::class)
class RequestShapeTest {

    private val site = MockWebServer()
    private val credentials = credentialsManager(ApplicationProvider.getApplicationContext<Application>())
    private val httpClient = apiHttpClient(OkHttpClient())

    private val agentSessionManager = object : AgentSessionManager by FakeAgentSessionManager() {
        override fun tokenForRequest(isWrite: Boolean) =
            if (isWrite) "token agent:write" else credentials.getAuthToken()
    }

    private fun provider() = FrappeApiServiceProvider(
        credentials,
        agentSessionManager,
        OAuthClient(credentials, httpClient),
        httpClient
    )

    private fun retrofitQuery(vararg params: Pair<String, String>): String =
        HttpUrl.Builder().scheme("https").host("site")
            .apply { params.forEach { (name, value) -> addQueryParameter(name, value) } }
            .build().encodedQuery!!

    @After
    fun tearDown() = site.close()

    @Test
    fun `the ticket list keeps retrofit's path and query encoding`() = runBlocking {
        site.enqueue(MockResponse(body = """{"data":[]}"""))
        site.start()
        val filters = """[["status","=","Open"],["subject","like","%refund & credit%"]]"""

        KtorFrappeApiService(httpClient, site.url("/").toString()).getTickets(filters = filters)

        val expected = retrofitQuery(
            "fields" to FrappeApiService.TICKET_FIELDS,
            "limit_page_length" to "9999",
            "order_by" to "creation desc",
            "filters" to filters
        )
        assertEquals("/api/resource/HD%20Ticket?$expected", site.takeRequest().target)
    }

    @Test
    fun `a path segment keeps retrofit's encoding`() = runBlocking {
        site.enqueue(MockResponse(body = """{"data":{"name":"Billing Team"}}"""))
        site.enqueue(MockResponse(body = """{"data":{"name":"rahul.agrawal@frappe.io"}}"""))
        site.start()
        val service = KtorFrappeApiService(httpClient, site.url("/").toString())

        service.getTeam("Billing Team")
        service.getUser("rahul.agrawal@frappe.io")

        assertEquals("/api/resource/HD%20Team/Billing%20Team", site.takeRequest().target)
        assertEquals("/api/resource/User/rahul.agrawal@frappe.io", site.takeRequest().target)
    }

    @Test
    fun `reads carry the login token and writes the agent's`() = runBlocking {
        site.enqueue(MockResponse(body = """{"data":[]}"""))
        site.enqueue(MockResponse(body = """{"data":{"name":"1042"}}"""))
        site.start()
        credentials.saveCredentials(site.url("/").toString(), "key", "secret")
        val service = provider().getService()

        service.getTickets()
        service.updateTicket("1042", UpdateTicketRequest(status = "Closed"))

        assertEquals("token key:secret", site.takeRequest().headers["Authorization"])
        assertEquals("token agent:write", site.takeRequest().headers["Authorization"])
    }

    @Test
    fun `an image on another host gets no token`() {
        credentials.saveCredentials("https://helpdesk.example.com", "key", "secret")

        assertNull(siteImageAuthorization("https://tracker.example.net/pixel.png", agentSessionManager, credentials))
    }

    @Test
    fun `a request with its own authorization keeps it`() = runBlocking {
        site.enqueue(MockResponse(body = """{"message":{"api_secret":"s"}}"""))
        site.start()
        credentials.saveCredentials(site.url("/").toString(), "key", "secret")

        provider().getService().generateKeys("token admin:secret", "priya.nair@example.com")

        assertEquals("token admin:secret", site.takeRequest().headers["Authorization"])
    }

    @Test
    fun `an expired oauth token is refreshed and the request replayed`() = runBlocking {
        site.dispatcher = object : Dispatcher() {
            override fun dispatch(request: RecordedRequest): MockResponse = when {
                request.url.encodedPath.endsWith("get_token") ->
                    MockResponse(body = """{"access_token":"refreshed","refresh_token":"refresh"}""")
                request.headers["Authorization"] == "Bearer expired" -> MockResponse(code = 401)
                else -> MockResponse(body = """{"message":"rahul.agrawal@frappe.io"}""")
            }
        }
        site.start()
        credentials.saveOAuthLogin(site.url("/").toString(), "client", "expired", "refresh")

        val user = provider().getService().getLoggedUser().message

        assertEquals("rahul.agrawal@frappe.io", user)
        site.takeRequest()
        site.takeRequest()
        assertEquals("Bearer refreshed", site.takeRequest().headers["Authorization"])
    }
}
