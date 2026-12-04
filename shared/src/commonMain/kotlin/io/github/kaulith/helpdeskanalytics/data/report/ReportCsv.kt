package io.github.kaulith.helpdeskanalytics.data.report

import io.github.kaulith.helpdeskanalytics.domain.model.report.ReportResult

/** CSV form of a [ReportResult], the bytes every platform's export writes. */
object ReportCsv {

    fun text(result: ReportResult): String {
        val sb = StringBuilder()
        sb.append(result.headers.joinToString(",") { csvEscape(it) }).append("\r\n")
        result.groups.forEach { group ->
            group.label?.let { sb.append(csvEscape(it)).append("\r\n") }
            group.rows.forEach { row ->
                sb.append(row.joinToString(",") { csvEscape(it) }).append("\r\n")
            }
        }
        return sb.toString()
    }

    private fun csvEscape(s: String): String {
        // Ticket text is customer-authored, and a spreadsheet reads a leading =, +, -, @ or
        // control character as a formula; the apostrophe forces the cell to stay text.
        // A lone dash is how an empty value prints and a negative number has to stay one.
        val startsFormula = when (s.firstOrNull()) {
            '-' -> s.length > 1 && s.toDoubleOrNull() == null
            else -> s.firstOrNull() in FORMULA_LEAD_CHARS
        }
        val cell = if (startsFormula) "'$s" else s
        return if (cell.any { it == ',' || it == '"' || it == '\n' || it == '\r' }) {
            "\"" + cell.replace("\"", "\"\"") + "\""
        } else {
            cell
        }
    }

    private val FORMULA_LEAD_CHARS = setOf('=', '+', '@', '\t', '\r')
}
