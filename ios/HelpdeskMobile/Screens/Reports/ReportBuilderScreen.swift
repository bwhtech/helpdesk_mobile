import SwiftUI

struct ReportBuilderScreen: View {
    let templateId: Int64?

    var body: some View {
        ContentUnavailableView("Report builder", systemImage: "doc.text.magnifyingglass")
            .navigationTitle(templateId == nil ? "New report" : "Report")
            .navigationBarTitleDisplayMode(.inline)
    }
}
