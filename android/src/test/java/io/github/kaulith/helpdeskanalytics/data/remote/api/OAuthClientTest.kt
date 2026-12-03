package io.github.kaulith.helpdeskanalytics.data.remote.api

import android.app.Application
import androidx.test.core.app.ApplicationProvider
import io.github.kaulith.helpdeskanalytics.testing.credentialsManager
import kotlinx.coroutines.runBlocking
import mockwebserver3.Dispatcher
import mockwebserver3.MockResponse
import mockwebserver3.MockWebServer
import mockwebserver3.RecordedRequest
import io.github.kaulith.helpdeskanalytics.di.apiHttpClient
import okhttp3.OkHttpClient
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config
import java.security.MessageDigest
import java.util.Base64

@RunWith(RobolectricTestRunner::class)
@Config(application = Application::class)
class OAuthClientTest {

    private val site = MockWebServer()

    @After
    fun tearDown() = site.close()

    @Test
    fun `a session refreshed while another site comes into use stays with its own site`() {
        val credentials = credentialsManager(ApplicationProvider.getApplicationContext<Application>())
        site.dispatcher = object : Dispatcher() {
            override fun dispatch(request: RecordedRequest): MockResponse {
                credentials.saveCredentials("https://helpdesk-mb.fsn.frappe.cloud", "key", "secret")
                return MockResponse(body = """{"access_token":"refreshed","refresh_token":"refresh"}""")
            }
        }
        site.start()
        credentials.saveOAuthLogin(site.url("/").toString(), "client", "expired", "refresh")

        runBlocking { OAuthClient(credentials, apiHttpClient(OkHttpClient())).refreshSession() }

        assertEquals("token key:secret", credentials.getAuthToken())
    }

    @Test
    fun `the authorize url carries the stored state and the challenge of the stored verifier`() {
        val credentials = credentialsManager(ApplicationProvider.getApplicationContext<Application>())

        val url = OAuthClient(credentials, apiHttpClient(OkHttpClient()))
            .beginAuthorization("https://support.frappe.io/", "a1b2c3")

        val request = credentials.getOAuthRequest()!!
        val challenge = Base64.getUrlEncoder().withoutPadding()
            .encodeToString(MessageDigest.getInstance("SHA-256").digest(request.codeVerifier.toByteArray()))
        assertEquals(
            "https://support.frappe.io/api/method/frappe.integrations.oauth2.authorize" +
                "?client_id=a1b2c3&response_type=code&scope=all" +
                "&redirect_uri=helpdesk%3A%2F%2Foauth%2Fcallback&state=${request.state}" +
                "&code_challenge=$challenge&code_challenge_method=S256",
            url
        )
    }
}
