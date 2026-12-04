package io.github.kaulith.helpdeskanalytics.domain.model.report

import org.junit.Assert.assertEquals
import org.junit.Test

class ReportConfigSerializationTest {

    @Test
    fun `templates saved before the key rename still open`() {
        val legacy = """
            {"columns":["ID","STATUS","CREATED"],
             "filters":[{"column":"PRIORITY","operator":"EQUALS","value":"Urgent"}],
             "groupBy":"AGENT",
             "sortBy":"RESOLUTION_HOURS",
             "sortDirection":"ASC",
             "dateRange":"THIS_MONTH"}
        """.trimIndent()

        val config = ReportConfig.fromTemplateJson(legacy)

        assertEquals(
            listOf(ReportColumn.ID, ReportColumn.STATUS, ReportColumn.CREATED),
            config.columns
        )
        assertEquals(ReportColumn.AGENT, config.groupBy)
        assertEquals(ReportColumn.RESOLUTION_HOURS, config.sortBy)
        assertEquals(SortDirection.ASC, config.sortDirection)
        assertEquals(DateRangePreset.THIS_MONTH, config.dateRange)
        assertEquals(ReportColumn.PRIORITY, config.filters.single().column)
        assertEquals(FilterOperator.EQUALS, config.filters.single().operator)
    }

    @Test
    fun `columns now persist by their stable key`() {
        val json = ReportConfig(columns = listOf(ReportColumn.STATUS)).toTemplateJson()

        assertEquals(true, json.contains(""""columns":["status"]"""))
        assertEquals(false, json.contains("STATUS"))
    }

    @Test
    fun `every column key survives a round trip`() {
        ReportColumn.entries.forEach { column ->
            val config = ReportConfig(columns = listOf(column), groupBy = column)
            val restored = ReportConfig.fromTemplateJson(config.toTemplateJson())
            assertEquals(column, restored.columns.single())
            assertEquals(column, restored.groupBy)
        }
    }
}
