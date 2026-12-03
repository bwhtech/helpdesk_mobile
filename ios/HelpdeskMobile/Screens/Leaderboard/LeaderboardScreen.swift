import SwiftUI

struct LeaderboardScreen: View {
    var body: some View {
        ContentUnavailableView(BottomNavScreen.leaderboard.label, systemImage: BottomNavScreen.leaderboard.systemImage)
            .navigationTitle(BottomNavScreen.leaderboard.label)
    }
}
