import SwiftUI

struct ReportsListScreen: View {
    let onOpenTemplate: (Int64?) -> Void

    var body: some View {
        List {
            Button("New report") { onOpenTemplate(nil) }
        }
        .navigationTitle("Reports")
    }
}
