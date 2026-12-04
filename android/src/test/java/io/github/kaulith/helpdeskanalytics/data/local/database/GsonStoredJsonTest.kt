package io.github.kaulith.helpdeskanalytics.data.local.database

import io.github.kaulith.helpdeskanalytics.domain.model.report.AggregateFunction
import io.github.kaulith.helpdeskanalytics.domain.model.report.ChartType
import io.github.kaulith.helpdeskanalytics.domain.model.report.DateRangePreset
import io.github.kaulith.helpdeskanalytics.domain.model.report.FilterOperator
import io.github.kaulith.helpdeskanalytics.domain.model.report.ReportAggregate
import io.github.kaulith.helpdeskanalytics.domain.model.report.ReportColumn
import io.github.kaulith.helpdeskanalytics.domain.model.report.ReportConfig
import io.github.kaulith.helpdeskanalytics.domain.model.report.ReportFilter
import io.github.kaulith.helpdeskanalytics.domain.model.report.ReportMode
import io.github.kaulith.helpdeskanalytics.domain.model.report.SortDirection
import io.github.kaulith.helpdeskanalytics.domain.model.report.fromTemplateJson
import com.google.gson.Gson
import kotlinx.datetime.LocalDate
import org.junit.Assert.assertEquals
import org.junit.Test

/** JSON that Gson wrote before the switch to kotlinx still reads back the same. */
class GsonStoredJsonTest {

    @Test
    fun `a string list Gson stored reads back`() {
        val emails = listOf("ann@example.com", "o'neil+desk=1@example.com", "a&b<c>@example.com")

        assertEquals(emails, Converters().toStringList(Gson().toJson(emails)))
    }

    @Test
    fun `a default template Gson stored reads back`() {
        val stored = """{"columns":["id","subject","status","priority","agent","created"],""" +
            """"filters":[],"sortBy":"created","sortDirection":"DESC","dateRange":"LAST_30",""" +
            """"mode":"DETAIL","aggregates":[{"function":"COUNT"}],"chartType":"NONE"}"""

        assertEquals(ReportConfig(), ReportConfig.fromTemplateJson(stored))
    }

    @Test
    fun `a template Gson stored with a null sort and a custom range reads back`() {
        val stored = """{"columns":["id","status"],""" +
            """"filters":[{"column":"priority","operator":"EQUALS","value":"Urgent & <high> = 1"}],""" +
            """"groupBy":"agent","sortDirection":"ASC","dateRange":"CUSTOM","mode":"SUMMARY",""" +
            """"aggregates":[{"function":"COUNT"},{"function":"AVG","column":"resolution_hours"}],""" +
            """"chartType":"BAR","customStart":"2026-01-01","customEnd":"2026-01-31"}"""

        val expected = ReportConfig(
            columns = listOf(ReportColumn.ID, ReportColumn.STATUS),
            filters = listOf(ReportFilter(ReportColumn.PRIORITY, FilterOperator.EQUALS, "Urgent & <high> = 1")),
            groupBy = ReportColumn.AGENT,
            sortBy = null,
            sortDirection = SortDirection.ASC,
            dateRange = DateRangePreset.CUSTOM,
            mode = ReportMode.SUMMARY,
            aggregates = listOf(
                ReportAggregate(AggregateFunction.COUNT),
                ReportAggregate(AggregateFunction.AVG, ReportColumn.RESOLUTION_HOURS)
            ),
            chartType = ChartType.BAR,
            customStart = LocalDate.parse("2026-01-01"),
            customEnd = LocalDate.parse("2026-01-31")
        )
        assertEquals(expected, ReportConfig.fromTemplateJson(stored))
    }
}
