package io.github.kaulith.helpdeskanalytics.data.remote.api

import io.github.kaulith.helpdeskanalytics.data.remote.dto.FrappeListResponse
import io.github.kaulith.helpdeskanalytics.data.remote.dto.FrappeMethodResponse
import io.github.kaulith.helpdeskanalytics.data.remote.dto.FrappeSingleResponse
import io.github.kaulith.helpdeskanalytics.data.remote.dto.AgentDto
import io.github.kaulith.helpdeskanalytics.data.remote.dto.GenerateKeysResponse
import io.github.kaulith.helpdeskanalytics.data.remote.dto.RunDocMethodRequest
import io.github.kaulith.helpdeskanalytics.data.remote.dto.TeamDto
import io.github.kaulith.helpdeskanalytics.data.remote.dto.TicketActivitiesDto
import io.github.kaulith.helpdeskanalytics.data.remote.dto.TicketDto
import io.github.kaulith.helpdeskanalytics.data.remote.dto.TimeZoneDto
import io.github.kaulith.helpdeskanalytics.data.remote.dto.TimelineDto
import io.github.kaulith.helpdeskanalytics.data.remote.dto.UpdateTicketRequest
import io.github.kaulith.helpdeskanalytics.data.remote.dto.UserApiKeyDto
import io.github.kaulith.helpdeskanalytics.data.remote.dto.UserDto
import io.github.kaulith.helpdeskanalytics.data.remote.endpoint
import io.github.kaulith.helpdeskanalytics.data.remote.frappeRequest
import io.github.kaulith.helpdeskanalytics.data.remote.jsonBody
import io.ktor.client.HttpClient
import io.ktor.http.HttpMethod
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

interface FrappeApiService {

    suspend fun getLoggedUser(): FrappeMethodResponse<String>

    suspend fun getTimeZone(): FrappeMethodResponse<TimeZoneDto>

    suspend fun getUser(email: String): FrappeSingleResponse<UserDto>

    suspend fun getTickets(
        fields: String = TICKET_FIELDS,
        limit: Int = 9999,
        orderBy: String = "creation desc",
        filters: String? = null
    ): FrappeListResponse<TicketDto>

    suspend fun getTicketCount(
        doctype: String = "HD Ticket",
        filters: String
    ): FrappeMethodResponse<Int>

    // Grouped/aggregated ticket reports. Column names vary per query, so the rows
    // stay untyped. `limit_page_length` defaults to 20 server-side; 0 lifts it.
    suspend fun getTicketSummary(
        doctype: String = "HD Ticket",
        fields: String,
        filters: String? = null,
        groupBy: String? = null,
        orderBy: String? = null,
        limit: Int = 0
    ): FrappeMethodResponse<List<JsonObject>>

    suspend fun getTicket(name: String): FrappeSingleResponse<TicketDto>

    suspend fun updateTicket(
        name: String,
        request: UpdateTicketRequest
    ): FrappeSingleResponse<TicketDto>

    // Helpdesk's own endpoint for a ticket. Returns comments + communications
    // together, and runs server-side so it isn't blocked by the generic REST
    // permissions on the Communication doctype. Helpdesk develop removed
    // get_ticket_activities, and later dropped comments from get_one as well.
    suspend fun getTicketActivities(
        ticket: String
    ): FrappeMethodResponse<TicketActivitiesDto>

    // Where Helpdesk develop's own desk reads ticket comments, now that they are
    // core Comment rows. It asks for nothing beyond read access to the ticket.
    suspend fun getTicketTimeline(
        ticket: String,
        doctype: String = "HD Ticket",
        visibleTypes: String = "[\"comment\"]"
    ): FrappeMethodResponse<TimelineDto>

    // Runs a whitelisted HD Ticket controller method (reply_via_agent, new_comment).
    suspend fun runDocMethod(request: RunDocMethodRequest): FrappeMethodResponse<JsonElement?>

    suspend fun getTeams(
        fields: String = TEAM_FIELDS,
        limit: Int = 100,
        orderBy: String = "name asc"
    ): FrappeListResponse<TeamDto>

    suspend fun getTeam(
        name: String
    ): FrappeSingleResponse<TeamDto>

    // Mints/rotates an agent's API secret. Caller must pass an admin (System
    // Manager) token explicitly, bypassing the default auth interceptor.
    suspend fun generateKeys(
        authorization: String,
        user: String
    ): FrappeMethodResponse<GenerateKeysResponse>

    suspend fun getUserApiKey(
        authorization: String,
        email: String,
        fields: String = "[\"api_key\"]"
    ): FrappeSingleResponse<UserApiKeyDto>

    suspend fun getAgents(
        fields: String = AGENT_FIELDS,
        filters: String = """[["is_active","=","1"]]""",
        limit: Int = 200,
        orderBy: String = "agent_name asc"
    ): FrappeListResponse<AgentDto>

    companion object {
        /**
         * The filter condition for an agent's tickets. `_assign` holds a JSON list of emails,
         * so the email is matched with its quotes; without them it also matches inside a
         * longer email.
         */
        fun assignedTo(agentEmail: String): String = """["_assign","like","%\"$agentEmail\"%"]"""

        const val TEAM_FIELDS = "[\"name\",\"team_name\"]"

        const val AGENT_FIELDS = "[\"name\",\"agent_name\",\"user\",\"is_active\",\"user_image\"]"

        const val TICKET_FIELDS = "[\"name\",\"subject\",\"status\",\"priority\"," +
                "\"creation\",\"modified\",\"first_responded_on\"," +
                "\"resolution_date\",\"last_agent_response\"," +
                "\"raised_by\",\"contact\",\"customer\"," +
                "\"_assign\",\"response_by\",\"resolution_by\"," +
                "\"first_response_time\",\"avg_response_time\",\"resolution_time\"," +
                "\"ticket_type\",\"sla\",\"agreement_status\"]"
    }
}

class KtorFrappeApiService(
    private val client: HttpClient,
    private val baseUrl: String
) : FrappeApiService {

    override suspend fun getLoggedUser(): FrappeMethodResponse<String> =
        get("api/method/frappe.auth.get_logged_user")

    override suspend fun getTimeZone(): FrappeMethodResponse<TimeZoneDto> =
        get("api/method/frappe.client.get_time_zone")

    override suspend fun getUser(email: String): FrappeSingleResponse<UserDto> =
        get("api/resource/User", email)

    override suspend fun getTickets(
        fields: String,
        limit: Int,
        orderBy: String,
        filters: String?
    ): FrappeListResponse<TicketDto> = get(
        "api/resource/HD%20Ticket",
        query = listOf("fields" to fields, "limit_page_length" to limit, "order_by" to orderBy, "filters" to filters)
    )

    override suspend fun getTicketCount(doctype: String, filters: String): FrappeMethodResponse<Int> =
        get("api/method/frappe.client.get_count", query = listOf("doctype" to doctype, "filters" to filters))

    override suspend fun getTicketSummary(
        doctype: String,
        fields: String,
        filters: String?,
        groupBy: String?,
        orderBy: String?,
        limit: Int
    ): FrappeMethodResponse<List<JsonObject>> = get(
        "api/method/frappe.client.get_list",
        query = listOf(
            "doctype" to doctype,
            "fields" to fields,
            "filters" to filters,
            "group_by" to groupBy,
            "order_by" to orderBy,
            "limit_page_length" to limit
        )
    )

    override suspend fun getTicket(name: String): FrappeSingleResponse<TicketDto> =
        get("api/resource/HD%20Ticket", name)

    override suspend fun updateTicket(name: String, request: UpdateTicketRequest): FrappeSingleResponse<TicketDto> =
        client.frappeRequest(HttpMethod.Put, endpoint(baseUrl, "api/resource/HD%20Ticket", name)) { jsonBody(request) }

    override suspend fun getTicketActivities(ticket: String): FrappeMethodResponse<TicketActivitiesDto> =
        get("api/method/helpdesk.helpdesk.doctype.hd_ticket.api.get_one", query = listOf("name" to ticket))

    override suspend fun getTicketTimeline(
        ticket: String,
        doctype: String,
        visibleTypes: String
    ): FrappeMethodResponse<TimelineDto> = get(
        "api/method/frappe.desk.form.activity.get_activity_timeline",
        query = listOf("name" to ticket, "doctype" to doctype, "visible_types" to visibleTypes)
    )

    override suspend fun runDocMethod(request: RunDocMethodRequest): FrappeMethodResponse<JsonElement?> =
        client.frappeRequest(HttpMethod.Post, endpoint(baseUrl, "api/method/run_doc_method")) { jsonBody(request) }

    override suspend fun getTeams(fields: String, limit: Int, orderBy: String): FrappeListResponse<TeamDto> = get(
        "api/resource/HD%20Team",
        query = listOf("fields" to fields, "limit_page_length" to limit, "order_by" to orderBy)
    )

    override suspend fun getTeam(name: String): FrappeSingleResponse<TeamDto> =
        get("api/resource/HD%20Team", name)

    override suspend fun generateKeys(authorization: String, user: String): FrappeMethodResponse<GenerateKeysResponse> =
        client.frappeRequest(
            HttpMethod.Post,
            endpoint(baseUrl, "api/method/frappe.core.doctype.user.user.generate_keys", query = listOf("user" to user)),
            authorization
        )

    override suspend fun getUserApiKey(
        authorization: String,
        email: String,
        fields: String
    ): FrappeSingleResponse<UserApiKeyDto> =
        get("api/resource/User", email, authorization, listOf("fields" to fields))

    override suspend fun getAgents(
        fields: String,
        filters: String,
        limit: Int,
        orderBy: String
    ): FrappeListResponse<AgentDto> = get(
        "api/resource/HD%20Agent",
        query = listOf("fields" to fields, "filters" to filters, "limit_page_length" to limit, "order_by" to orderBy)
    )

    private suspend inline fun <reified T> get(
        path: String,
        segment: String? = null,
        authorization: String? = null,
        query: List<Pair<String, Any?>> = emptyList()
    ): T = client.frappeRequest(HttpMethod.Get, endpoint(baseUrl, path, segment, query), authorization)
}
