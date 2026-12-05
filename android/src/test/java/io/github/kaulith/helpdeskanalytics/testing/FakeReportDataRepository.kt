package io.github.kaulith.helpdeskanalytics.testing

import io.github.kaulith.helpdeskanalytics.domain.model.report.ReportData
import io.github.kaulith.helpdeskanalytics.domain.model.report.ReportQuery
import io.github.kaulith.helpdeskanalytics.domain.model.report.SummaryRow
import io.github.kaulith.helpdeskanalytics.domain.repository.ReportDataRepository
import io.github.kaulith.helpdeskanalytics.util.Result
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.emptyFlow
import kotlinx.coroutines.flow.flowOf

class FakeReportDataRepository : ReportDataRepository {

    val queries = mutableListOf<ReportQuery>()

    var answers = true

    override fun runReport(query: ReportQuery): Flow<Result<ReportData>> {
        queries += query
        if (!answers) return emptyFlow()
        val data = when (query) {
            is ReportQuery.Detail -> ReportData.Detail(emptyList(), serverTotal = 0, truncated = false)
            is ReportQuery.Summary -> ReportData.Summary(
                listOf(SummaryRow("Open", List(query.sources.size) { 1.0 })),
                ignoredFilters = emptyList()
            )
        }
        return flowOf(Result.Success(data))
    }

    override suspend fun distinctValues(frappeField: String): Result<List<String>> = Result.Success(emptyList())
}
