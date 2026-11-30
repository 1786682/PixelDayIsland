import ActivityKit
import BackgroundTasks
import SwiftUI

@main
struct PixelDayIslandApp: App {
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .background {
                Self.scheduleRefresh()
            }
        }
        .backgroundTask(.appRefresh("com.pixelisland.dayapp.refresh")) {
            Self.scheduleRefresh()
            await Self.refreshLiveActivitiesInBackground()
        }
    }

    nonisolated static func scheduleRefresh() {
        let req = BGAppRefreshTaskRequest(identifier: "com.pixelisland.dayapp.refresh")
        req.earliestBeginDate = Date(timeIntervalSinceNow: 15 * 60)
        try? BGTaskScheduler.shared.submit(req)
    }

    static func refreshLiveActivitiesInBackground() async {
        let now = Date()
        let liveX = DaySchedule.logicX(for: now)
        for activity in Activity<DayIslandAttributes>.activities {
            if activity.content.state.isLiveMode {
                let nextState = DayIslandAttributes.ContentState(
                    logicX: liveX,
                    isLiveMode: true,
                    updatedAt: now
                )
                await activity.update(ActivityContent(state: nextState, staleDate: nil))
            }
        }
    }
}