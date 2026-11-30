import AppIntents

@available(iOS 17.0, *)
struct DayIslandShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: SyncLiveTimeIntent(),
            phrases: [
                "同步 \(.applicationName) 状态",
                "刷新 \(.applicationName)"
            ],
            shortTitle: "同步作息状态",
            systemImageName: "sparkles"
        )
    }
}