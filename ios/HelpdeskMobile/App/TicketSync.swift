import BackgroundTasks
@preconcurrency import Shared

// iOS side of Android's SyncWorker: a periodic ticket refresh, at most every SYNC_INTERVAL_MINUTES.
enum TicketSync {
    static let taskIdentifier = "io.github.kaulith.helpdeskanalytics.refresh"

    static func schedule() {
        let request = BGAppRefreshTaskRequest(identifier: taskIdentifier)
        request.earliestBeginDate = .now.addingTimeInterval(TimeInterval(Constants.shared.SYNC_INTERVAL_MINUTES * 60))
        try? BGTaskScheduler.shared.submit(request)
    }

    // A failed run is not retried; the next interval is the retry, as on Android.
    static func run() async {
        schedule()
        _ = try? await Repositories.shared.tickets.refresh()
    }
}
