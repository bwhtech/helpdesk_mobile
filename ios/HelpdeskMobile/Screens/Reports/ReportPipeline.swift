import Foundation
@preconcurrency import Shared

struct ReportPipeline: Sendable {
    func query(for config: ReportConfig) -> any ReportQuery {
        ReportQueryBuilder.shared.build(config: config, today: .from(Date()))
    }

    func result(config: ReportConfig, data: any ReportData) -> ReportResult {
        ReportEngine.shared.build(config: config, data: data)
    }

    // Plain join until shared exports `csvText` (quoting and formula escaping live there).
    func csvText(_ result: ReportResult) -> String {
        let lines = [result.headers] + result.groups.flatMap { group in
            (group.label.map { [[$0]] } ?? []) + group.rows
        }
        return lines.map { $0.joined(separator: ",") }.joined(separator: "\r\n") + "\r\n"
    }
}
