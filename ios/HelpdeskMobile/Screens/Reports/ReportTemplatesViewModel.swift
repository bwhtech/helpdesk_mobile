import Foundation
import Observation
@preconcurrency import Shared

@Observable
@MainActor
final class ReportTemplatesViewModel {
    private(set) var templates: [ReportTemplate] = []

    private let repository: any ReportRepository

    init(repository: any ReportRepository) {
        self.repository = repository
    }

    func observe() async {
        for await templates in repository.observeTemplates() {
            self.templates = templates
        }
    }

    func duplicateTemplate(_ template: ReportTemplate) {
        guard let config = template.config else { return }
        let name = copyName(template.name)
        Task { _ = try? await repository.saveTemplate(name: name, config: config, id: nil) }
    }

    func deleteTemplate(id: Int64) {
        Task { try? await repository.deleteTemplate(id: id) }
    }

    private func copyName(_ name: String) -> String {
        let taken = Set(templates.map(\.name))
        let base = "\(name) copy"
        guard taken.contains(base) else { return base }
        return (2...).lazy.map { "\(base) \($0)" }.first { !taken.contains($0) } ?? base
    }
}
