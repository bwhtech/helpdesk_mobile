@file:OptIn(ExperimentalSerializationApi::class)

package io.github.kaulith.helpdeskanalytics.domain.model.report

import io.github.kaulith.helpdeskanalytics.domain.model.Ticket
import io.github.kaulith.helpdeskanalytics.domain.model.agentResolutionSla
import io.github.kaulith.helpdeskanalytics.domain.model.firstResponseSla
import io.github.kaulith.helpdeskanalytics.domain.model.resolutionSla
import kotlin.time.Instant
import kotlinx.datetime.TimeZone
import kotlinx.datetime.number
import kotlinx.datetime.toLocalDateTime
import kotlinx.serialization.ExperimentalSerializationApi
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonNames

enum class ColumnType { TEXT, NUMBER, DATE, BOOL }

/**
 * A field of [Ticket] that can be projected into a report column. [key] is the
 * stable identifier persisted in saved templates, so never rename existing keys.
 *
 * [frappeField] is the matching column on `HD Ticket`. Columns without one are
 * computed in Kotlin, so the server can neither filter, group, nor aggregate
 * them, so those reports have to run over fetched rows.
 */
@Serializable
enum class ReportColumn(
    val key: String,
    val label: String,
    val type: ColumnType,
    val frappeField: String? = null,
    private val secondsPerUnit: Double = 1.0
) {
    @SerialName("id") @JsonNames("ID")
    ID("id", "Ticket ID", ColumnType.TEXT, "name"),

    @SerialName("subject") @JsonNames("SUBJECT")
    SUBJECT("subject", "Subject", ColumnType.TEXT, "subject"),

    @SerialName("status") @JsonNames("STATUS")
    STATUS("status", "Status", ColumnType.TEXT, "status"),

    @SerialName("priority") @JsonNames("PRIORITY")
    PRIORITY("priority", "Priority", ColumnType.TEXT, "priority"),

    @SerialName("agent") @JsonNames("AGENT")
    AGENT("agent", "Assigned agent", ColumnType.TEXT, "_assign"),

    @SerialName("customer") @JsonNames("CUSTOMER")
    CUSTOMER("customer", "Customer", ColumnType.TEXT, "customer"),

    @SerialName("ticket_type") @JsonNames("TICKET_TYPE")
    TICKET_TYPE("ticket_type", "Type", ColumnType.TEXT, "ticket_type"),

    @SerialName("sla") @JsonNames("SLA")
    SLA("sla", "SLA policy", ColumnType.TEXT, "sla"),

    @SerialName("sla_status") @JsonNames("SLA_STATUS")
    SLA_STATUS("sla_status", "SLA status", ColumnType.TEXT, "agreement_status"),

    @SerialName("first_response_sla") @JsonNames("FIRST_RESPONSE_SLA")
    FIRST_RESPONSE_SLA("first_response_sla", "First response SLA", ColumnType.TEXT),

    @SerialName("resolution_sla") @JsonNames("RESOLUTION_SLA")
    RESOLUTION_SLA("resolution_sla", "Resolution SLA", ColumnType.TEXT),

    @SerialName("agent_resolution_sla") @JsonNames("AGENT_RESOLUTION_SLA")
    AGENT_RESOLUTION_SLA("agent_resolution_sla", "Resolution SLA (agent)", ColumnType.TEXT),

    @SerialName("created") @JsonNames("CREATED")
    CREATED("created", "Created", ColumnType.DATE, "creation"),

    @SerialName("modified") @JsonNames("MODIFIED")
    MODIFIED("modified", "Last modified", ColumnType.DATE, "modified"),

    @SerialName("first_responded") @JsonNames("FIRST_RESPONDED")
    FIRST_RESPONDED("first_responded", "First responded", ColumnType.DATE, "first_responded_on"),

    @SerialName("resolved") @JsonNames("RESOLVED")
    RESOLVED("resolved", "Resolved", ColumnType.DATE, "resolution_date"),

    @SerialName("response_by") @JsonNames("RESPONSE_BY")
    RESPONSE_BY("response_by", "Response due", ColumnType.DATE, "response_by"),

    @SerialName("resolution_by") @JsonNames("RESOLUTION_BY")
    RESOLUTION_BY("resolution_by", "Resolution due", ColumnType.DATE, "resolution_by"),

    @SerialName("last_agent_reply") @JsonNames("LAST_AGENT_REPLY")
    LAST_AGENT_REPLY("last_agent_reply", "Last agent reply", ColumnType.DATE, "last_agent_response"),

    @SerialName("first_response_min") @JsonNames("FIRST_RESPONSE_MIN")
    FIRST_RESPONSE_MIN("first_response_min", "First response (min)", ColumnType.NUMBER, "first_response_time", 60.0),

    @SerialName("avg_response_min") @JsonNames("AVG_RESPONSE_MIN")
    AVG_RESPONSE_MIN("avg_response_min", "Avg response (min)", ColumnType.NUMBER, "avg_response_time", 60.0),

    @SerialName("resolution_hours") @JsonNames("RESOLUTION_HOURS")
    RESOLUTION_HOURS("resolution_hours", "Resolution (hrs)", ColumnType.NUMBER, "resolution_time", 3600.0),

    @SerialName("age_hours") @JsonNames("AGE_HOURS")
    AGE_HOURS("age_hours", "Age (hrs)", ColumnType.NUMBER),

    @SerialName("overdue") @JsonNames("OVERDUE")
    OVERDUE("overdue", "Overdue", ColumnType.BOOL);

    fun textValue(t: Ticket): String = when (this) {
        ID -> t.id
        SUBJECT -> t.subject
        STATUS -> t.status.value
        PRIORITY -> t.priority.value
        AGENT -> t.assignedTo ?: t.assignees.firstOrNull() ?: "Unassigned"
        // Must be the `customer` link this column filters and groups on, not the contact.
        CUSTOMER -> t.customerId ?: "-"
        TICKET_TYPE -> t.ticketType ?: "-"
        SLA -> t.sla ?: "-"
        SLA_STATUS -> t.agreementStatus ?: "-"
        FIRST_RESPONSE_SLA -> t.firstResponseSla().label
        RESOLUTION_SLA -> t.resolutionSla().label
        AGENT_RESOLUTION_SLA -> t.agentResolutionSla().label
        else -> ""
    }

    fun numberValue(t: Ticket): Double? = when (this) {
        FIRST_RESPONSE_MIN -> t.firstResponseTimeMinutes?.toDouble()
        AVG_RESPONSE_MIN -> t.avgResponseTimeMinutes?.toDouble()
        RESOLUTION_HOURS -> t.resolutionTimeHours?.toDouble()
        AGE_HOURS -> t.ageInHours().toDouble()
        else -> null
    }

    fun dateValue(t: Ticket): Instant? = when (this) {
        CREATED -> t.createdAt
        MODIFIED -> t.modifiedAt
        FIRST_RESPONDED -> t.firstRespondedAt
        RESOLVED -> t.resolvedAt
        RESPONSE_BY -> t.responseBy
        RESOLUTION_BY -> t.resolutionBy
        LAST_AGENT_REPLY -> t.lastAgentResponseAt
        else -> null
    }

    fun boolValue(t: Ticket): Boolean = when (this) {
        OVERDUE -> t.isOverdue()
        else -> false
    }

    /** Human-readable cell text used in the preview table and every export. */
    fun display(t: Ticket): String = when (type) {
        ColumnType.TEXT -> textValue(t)
        ColumnType.NUMBER -> numberValue(t)?.let { formatNumber(it) } ?: "-"
        ColumnType.DATE -> dateValue(t)?.let { formatDate(it) } ?: "-"
        ColumnType.BOOL -> if (boolValue(t)) "Yes" else "No"
    }

    /** Frappe stores durations in seconds; report columns show minutes or hours. */
    fun toDisplayUnit(serverValue: Double): Double = serverValue / secondsPerUnit

    fun toServerUnit(displayValue: Double): Double = displayValue * secondsPerUnit

    companion object {
        fun fromKey(key: String): ReportColumn? = entries.find { it.key == key }

        /** Columns the server can filter on; the rest are computed here. */
        val serverFilterable: List<ReportColumn> by lazy {
            entries.filter { it.frappeField != null && it.type != ColumnType.BOOL }
        }

        /** Text columns the server can `GROUP BY`. */
        val groupable: List<ReportColumn> by lazy {
            entries.filter { it.frappeField != null && it.type == ColumnType.TEXT }
        }

        /** Numeric columns the server can `SUM` and average. */
        val aggregatable: List<ReportColumn> by lazy {
            entries.filter { it.frappeField != null && it.type == ColumnType.NUMBER }
        }
    }
}

fun formatNumber(v: Double): String =
    if (v == v.toLong().toDouble()) v.toLong().toString() else formatOneDecimal(v)

private fun formatDate(i: Instant): String {
    val dt = i.toLocalDateTime(TimeZone.currentSystemDefault())
    fun pad(n: Int) = n.toString().padStart(2, '0')
    return "${dt.year}-${pad(dt.month.number)}-${pad(dt.day)} ${pad(dt.hour)}:${pad(dt.minute)}"
}
