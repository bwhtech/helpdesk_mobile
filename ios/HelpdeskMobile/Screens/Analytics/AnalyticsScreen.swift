import SwiftUI

struct AnalyticsScreen: View {
    var body: some View {
        ContentUnavailableView(BottomNavScreen.analytics.label, systemImage: BottomNavScreen.analytics.systemImage)
            .navigationTitle(BottomNavScreen.analytics.label)
    }
}
