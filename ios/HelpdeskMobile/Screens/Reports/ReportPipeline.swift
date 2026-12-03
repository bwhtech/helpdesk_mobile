@preconcurrency import Shared

// The report steps Android keeps in `data/report` (ReportQueryBuilder, ReportEngine, ReportExporter.csvText).
// They reach iOS with shared S5; until then a stub stands in.
protocol ReportPipeline: Sendable {
    func query(for config: ReportConfig) -> any ReportQuery
    func result(config: ReportConfig, data: any ReportData) -> ReportResult
    func csvText(_ result: ReportResult) -> String
}
