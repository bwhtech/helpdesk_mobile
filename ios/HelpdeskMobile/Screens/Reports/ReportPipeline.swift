import Foundation
@preconcurrency import Shared

struct ReportPipeline: Sendable {
    func query(for config: ReportConfig) -> any ReportQuery {
        ReportQueryBuilder.shared.build(config: config, today: .from(Date()))
    }

    func result(config: ReportConfig, data: any ReportData) -> ReportResult {
        ReportEngine.shared.build(config: config, data: data)
    }

    func csvText(_ result: ReportResult) -> String {
        ReportCsv.shared.text(result: result)
    }
}
