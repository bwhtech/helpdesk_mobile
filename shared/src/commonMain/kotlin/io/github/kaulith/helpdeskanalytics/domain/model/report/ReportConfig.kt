package io.github.kaulith.helpdeskanalytics.domain.model.report

import io.github.kaulith.helpdeskanalytics.domain.model.Ticket
import kotlin.time.Clock
import kotlinx.datetime.DateTimeUnit
import kotlin.time.Instant
import kotlinx.datetime.LocalDate
import kotlinx.datetime.TimeZone
import kotlinx.datetime.minus
import kotlinx.datetime.todayIn
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable

@Serializable
enum class FilterOperator(val label: String) {
    @SerialName("EQUALS")
    EQUALS("is"),

    @SerialName("NOT_EQUALS")
    NOT_EQUALS("is not"),

    @SerialName("CONTAINS")
    CONTAINS("contains"),

    @SerialName("GREATER_THAN")
    GREATER_THAN("greater than"),

    @SerialName("LESS_THAN")
    LESS_THAN("less than");

    companion object {
        fun forType(type: ColumnType): List<FilterOperator> = when (type) {
            ColumnType.TEXT -> listOf(EQUALS, NOT_EQUALS, CONTAINS)
            ColumnType.NUMBER -> listOf(EQUALS, NOT_EQUALS, GREATER_THAN, LESS_THAN)
            ColumnType.BOOL -> listOf(EQUALS)
            ColumnType.DATE -> listOf(EQUALS, GREATER_THAN, LESS_THAN)
        }
    }
}

@Serializable
data class ReportFilter(
    @SerialName("column") val column: ReportColumn,
    @SerialName("operator") val operator: FilterOperator,
    @SerialName("value") val value: String
)

@Serializable
enum class SortDirection {
    @SerialName("ASC")
    ASC,

    @SerialName("DESC")
    DESC
}

@Serializable
enum class DateRangePreset(val label: String) {
    @SerialName("ALL")
    ALL("All time"),

    @SerialName("TODAY")
    TODAY("Today"),

    @SerialName("LAST_7")
    LAST_7("Last 7 days"),

    @SerialName("LAST_30")
    LAST_30("Last 30 days"),

    @SerialName("THIS_MONTH")
    THIS_MONTH("This month"),

    @SerialName("CUSTOM")
    CUSTOM("Custom range")
}

/** How a report reads the data: one row per ticket, or one row per group. */
@Serializable
enum class ReportMode(val label: String) {
    @SerialName("DETAIL")
    DETAIL("Tickets"),

    @SerialName("SUMMARY")
    SUMMARY("Summary")
}

@Serializable
enum class AggregateFunction(val label: String) {
    @SerialName("COUNT")
    COUNT("Count"),

    @SerialName("SUM")
    SUM("Sum"),

    @SerialName("AVG")
    AVG("Average")
}

/** [column] is null for [AggregateFunction.COUNT], which counts rows rather than values. */
@Serializable
data class ReportAggregate(
    @SerialName("function") val function: AggregateFunction,
    @SerialName("column") val column: ReportColumn? = null
) {
    val label: String
        get() = column?.let { "${function.label} of ${it.label}" } ?: "Ticket count"
}

@Serializable
enum class ChartType(val label: String) {
    @SerialName("NONE")
    NONE("No chart"),

    @SerialName("BAR")
    BAR("Bar chart"),

    @SerialName("DONUT")
    DONUT("Donut chart")
}

/** Full definition of a report: what a saved template stores. */
@Serializable
data class ReportConfig(
    @SerialName("columns") val columns: List<ReportColumn> = DEFAULT_COLUMNS,
    @SerialName("filters") val filters: List<ReportFilter> = emptyList(),
    @SerialName("groupBy") val groupBy: ReportColumn? = null,
    @SerialName("sortBy") val sortBy: ReportColumn? = ReportColumn.CREATED,
    @SerialName("sortDirection") val sortDirection: SortDirection = SortDirection.DESC,
    @SerialName("dateRange") val dateRange: DateRangePreset = DateRangePreset.LAST_30,
    @SerialName("mode") val mode: ReportMode = ReportMode.DETAIL,
    @SerialName("aggregates") val aggregates: List<ReportAggregate> = DEFAULT_AGGREGATES,
    @SerialName("chartType") val chartType: ChartType = ChartType.NONE,
    @SerialName("customStart") val customStart: LocalDate? = null,
    @SerialName("customEnd") val customEnd: LocalDate? = null
) {
    /** Inclusive local-date bounds on ticket creation, or null to cover every ticket. */
    fun dateBounds(
        today: LocalDate = Clock.System.todayIn(TimeZone.currentSystemDefault())
    ): ClosedRange<LocalDate>? = when (dateRange) {
        DateRangePreset.ALL -> null
        DateRangePreset.TODAY -> today..today
        DateRangePreset.LAST_7 -> today.minus(7, DateTimeUnit.DAY)..today
        DateRangePreset.LAST_30 -> today.minus(30, DateTimeUnit.DAY)..today
        DateRangePreset.THIS_MONTH -> LocalDate(today.year, today.month, 1)..today
        DateRangePreset.CUSTOM -> customStart?.let { start -> customEnd?.let { start..it } }
    }

    companion object {
        val DEFAULT_COLUMNS = listOf(
            ReportColumn.ID,
            ReportColumn.SUBJECT,
            ReportColumn.STATUS,
            ReportColumn.PRIORITY,
            ReportColumn.AGENT,
            ReportColumn.CREATED
        )

        val DEFAULT_AGGREGATES = listOf(ReportAggregate(AggregateFunction.COUNT))

        // Swift gets no all-defaults init from Kotlin/Native.
        fun default(): ReportConfig = ReportConfig()
    }
}

/** [config] is null when the stored JSON could not be read. */
data class ReportTemplate(
    val id: Long,
    val name: String,
    val config: ReportConfig?,
    val updatedAt: Instant
)

/** One summary bucket. [values] lines up with `ReportConfig.aggregates`, unscaled. */
data class SummaryRow(
    val label: String,
    val values: List<Double?>
)

/** What a report query returned, before projection into display text. */
sealed interface ReportData {
    data class Detail(
        val tickets: List<Ticket>,
        val serverTotal: Int,
        val truncated: Boolean
    ) : ReportData

    data class Summary(
        val rows: List<SummaryRow>,
        val ignoredFilters: List<ReportColumn>
    ) : ReportData
}

/** One group of rows. [label] is null for an ungrouped report. */
data class ReportGroup(
    val label: String?,
    val rows: List<List<String>>
)

data class ChartPoint(val label: String, val value: Double)

/** Computed report ready for display and export. */
data class ReportResult(
    val headers: List<String>,
    val groups: List<ReportGroup>,
    val totalRows: Int,
    /** Tickets matching the server-side filters, before the detail row cap. */
    val serverTotal: Int? = null,
    val truncated: Boolean = false,
    val chart: List<ChartPoint> = emptyList(),
    /** Filters the summary query could not push to the server, so they went unapplied. */
    val ignoredFilters: List<ReportColumn> = emptyList()
)
