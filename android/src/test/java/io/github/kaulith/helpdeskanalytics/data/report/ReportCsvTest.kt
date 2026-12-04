package io.github.kaulith.helpdeskanalytics.data.report

import io.github.kaulith.helpdeskanalytics.domain.model.report.ReportGroup
import io.github.kaulith.helpdeskanalytics.domain.model.report.ReportResult
import org.junit.Assert.assertEquals
import org.junit.Test

class ReportCsvTest {

    @Test
    fun `a cell that starts with a minus is exported as text`() {
        val result = ReportResult(
            headers = listOf("Subject"),
            groups = listOf(ReportGroup(label = null, rows = listOf(listOf("-2+3")))),
            totalRows = 1
        )

        assertEquals("Subject\r\n'-2+3\r\n", ReportCsv.text(result))
    }
}
