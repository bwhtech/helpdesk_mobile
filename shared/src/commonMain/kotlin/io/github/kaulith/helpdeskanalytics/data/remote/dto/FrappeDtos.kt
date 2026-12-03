package io.github.kaulith.helpdeskanalytics.data.remote.dto

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable

@Serializable
data class FrappeListResponse<T>(
    @SerialName("data") val data: List<T>
)

@Serializable
data class FrappeSingleResponse<T>(
    @SerialName("data") val data: T
)

@Serializable
data class FrappeMethodResponse<T>(
    @SerialName("message") val message: T
)

@Serializable
data class TicketDto(
    @SerialName("name") val name: String,
    @SerialName("subject") val subject: String?,
    @SerialName("status") val status: String?,
    @SerialName("priority") val priority: String?,
    @SerialName("agent") val agent: String?,
    @SerialName("creation") val creation: String?,
    @SerialName("modified") val modified: String?,
    @SerialName("first_responded_on") val firstRespondedOn: String?,
    @SerialName("resolution_date") val resolutionDate: String?,
    @SerialName("last_agent_response") val lastAgentResponse: String?,
    @SerialName("raised_by") val raisedBy: String?,
    @SerialName("contact") val contact: String?,
    @SerialName("customer") val customer: String?,
    @SerialName("_assign") val assign: String?,
    @SerialName("response_by") val responseBy: String?,
    @SerialName("resolution_by") val resolutionBy: String?,
    @SerialName("first_response_time") val firstResponseTime: Double?,
    @SerialName("avg_response_time") val avgResponseTime: Double?,
    @SerialName("resolution_time") val resolutionTime: Double?,
    @SerialName("ticket_type") val ticketType: String?,
    @SerialName("sla") val sla: String?,
    @SerialName("agreement_status") val agreementStatus: String?,
    @SerialName("description") val description: String?,
    @SerialName("last_customer_response") val lastCustomerResponse: String? = null
)

@Serializable
data class UserDto(
    @SerialName("name") val name: String,
    @SerialName("full_name") val fullName: String?,
    @SerialName("email") val email: String?,
    @SerialName("roles") val roles: List<RoleDto>?
)

@Serializable
data class RoleDto(
    @SerialName("role") val role: String?
)

// A File attached to a comment or communication.
@Serializable
data class AttachmentDto(
    @SerialName("name") val name: String,
    @SerialName("file_url") val fileUrl: String?,
    @SerialName("file_name") val fileName: String?
)

// Maps the HD Ticket Comment doctype (internal agent notes).
@Serializable
data class CommentDto(
    @SerialName("name") val name: String,
    @SerialName("content") val content: String?,
    @SerialName("commented_by") val commentedBy: String?,
    @SerialName("creation") val creation: String?,
    @SerialName("attachments") val attachments: List<AttachmentDto>? = null
)

// Maps the Communication doctype (the customer email thread on a ticket).
@Serializable
data class CommunicationDto(
    @SerialName("name") val name: String,
    @SerialName("content") val content: String?,
    @SerialName("sender") val sender: String?,
    @SerialName("recipients") val recipients: String?,
    @SerialName("cc") val cc: String?,
    @SerialName("sent_or_received") val sentOrReceived: String?,
    @SerialName("creation") val creation: String?,
    @SerialName("subject") val subject: String?,
    @SerialName("attachments") val attachments: List<AttachmentDto>? = null
)

// Payload of helpdesk's get_ticket_activities: the ticket conversation.
@Serializable
data class TimeZoneDto(
    @SerialName("time_zone") val timeZone: String?
)

@Serializable
data class TicketActivitiesDto(
    @SerialName("comments") val comments: List<CommentDto>? = null,
    @SerialName("communications") val communications: List<CommunicationDto>? = null
)

// Payload of frappe's get_activity_timeline, read for its comment rows only.
@Serializable
data class TimelineDto(
    @SerialName("activities") val activities: List<TimelineActivityDto>? = null
)

@Serializable
data class TimelineActivityDto(
    @SerialName("type") val type: String?,
    @SerialName("timestamp") val timestamp: String?,
    @SerialName("author") val author: TimelineAuthorDto?,
    @SerialName("data") val data: TimelineCommentDto?
)

@Serializable
data class TimelineAuthorDto(
    @SerialName("email") val email: String?
)

@Serializable
data class TimelineCommentDto(
    @SerialName("name") val name: String?,
    @SerialName("content") val content: String?,
    @SerialName("attachments") val attachments: List<AttachmentDto>? = null
)

// frappe.core.doctype.user.user.generate_keys response.
@Serializable
data class GenerateKeysResponse(
    @SerialName("api_secret") val apiSecret: String?
)

// Minimal User payload for reading back an agent's api_key.
@Serializable
data class UserApiKeyDto(
    @SerialName("api_key") val apiKey: String?
)

// Body for frappe's run_doc_method, which runs a whitelisted controller method on a document.
@Serializable
data class RunDocMethodRequest(
    @SerialName("dt") val dt: String = "HD Ticket",
    @SerialName("dn") val dn: String,
    @SerialName("method") val method: String,
    @SerialName("args") val args: Map<String, String>
)

@Serializable
data class UpdateTicketRequest(
    @SerialName("status") val status: String? = null,
    @SerialName("priority") val priority: String? = null
)

@Serializable
data class TeamDto(
    @SerialName("name") val name: String,
    @SerialName("team_name") val teamName: String?,
    @SerialName("users") val users: List<TeamMemberDto>?
)

@Serializable
data class TeamMemberDto(
    @SerialName("user") val user: String?
)

@Serializable
data class AgentDto(
    @SerialName("name") val name: String,
    @SerialName("agent_name") val agentName: String?,
    @SerialName("user") val user: String?,
    @SerialName("is_active") val isActive: Int?,
    @SerialName("user_image") val userImage: String?
)
