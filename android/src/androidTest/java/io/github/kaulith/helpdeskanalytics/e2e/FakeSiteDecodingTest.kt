package io.github.kaulith.helpdeskanalytics.e2e

import androidx.test.platform.app.InstrumentationRegistry
import io.github.kaulith.helpdeskanalytics.data.remote.dto.AgentDto
import io.github.kaulith.helpdeskanalytics.data.remote.dto.FrappeListResponse
import io.github.kaulith.helpdeskanalytics.data.remote.dto.FrappeMethodResponse
import io.github.kaulith.helpdeskanalytics.data.remote.dto.FrappeSingleResponse
import io.github.kaulith.helpdeskanalytics.data.remote.dto.TeamDto
import io.github.kaulith.helpdeskanalytics.data.remote.dto.TicketActivitiesDto
import io.github.kaulith.helpdeskanalytics.data.remote.dto.TicketDto
import io.github.kaulith.helpdeskanalytics.data.remote.dto.TimeZoneDto
import io.github.kaulith.helpdeskanalytics.data.remote.dto.UserDto
import io.github.kaulith.helpdeskanalytics.data.remote.frappeJson
import kotlinx.serialization.KSerializer
import kotlinx.serialization.builtins.nullable
import kotlinx.serialization.builtins.serializer
import kotlinx.serialization.json.JsonElement
import org.junit.Assert.assertEquals
import org.junit.Test

class FakeSiteDecodingTest {

    private val assets = InstrumentationRegistry.getInstrumentation().context.assets

    private val responseTypes: Map<String, KSerializer<*>> = mapOf(
        "api/resource/HD Agent" to FrappeListResponse.serializer(AgentDto.serializer()),
        "api/resource/HD Ticket" to FrappeListResponse.serializer(TicketDto.serializer()),
        "api/resource/HD Ticket/104" to FrappeSingleResponse.serializer(TicketDto.serializer()),
        "api/resource/HD Team" to FrappeListResponse.serializer(TeamDto.serializer()),
        "api/resource/HD Team/Billing" to FrappeSingleResponse.serializer(TeamDto.serializer()),
        "api/resource/User/ann@x.io" to FrappeSingleResponse.serializer(UserDto.serializer()),
        "api/method/frappe.auth.get_logged_user" to FrappeMethodResponse.serializer(String.serializer()),
        "api/method/frappe.client.get_count" to FrappeMethodResponse.serializer(Int.serializer()),
        "api/method/frappe.client.get_time_zone" to FrappeMethodResponse.serializer(TimeZoneDto.serializer()),
        "api/method/helpdesk.helpdesk.doctype.hd_ticket.api.get_one" to
            FrappeMethodResponse.serializer(TicketActivitiesDto.serializer()),
        "api/method/run_doc_method" to FrappeMethodResponse.serializer(JsonElement.serializer().nullable)
    )

    private fun responsePaths(dir: String): List<String> =
        assets.list(dir).orEmpty().flatMap { entry ->
            val path = "$dir/$entry"
            if (entry.endsWith(".json")) listOf(path.removeSuffix(".json")) else responsePaths(path)
        }

    @Test
    fun every_fake_site_response_decodes_into_its_dto() {
        val paths = responsePaths("fake_site").map { it.removePrefix("fake_site/") }
        assertEquals(responseTypes.keys.sorted(), paths.sorted())

        responseTypes.forEach { (path, serializer) ->
            val body = assets.open("fake_site/$path.json").bufferedReader().use { it.readText() }
            frappeJson.decodeFromString(serializer, body)
        }
    }
}
