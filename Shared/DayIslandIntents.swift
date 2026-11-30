import ActivityKit
import AppIntents
import Foundation

public struct ShiftSceneIntent: LiveActivityIntent {
    public static var title: LocalizedStringResource = "切换作息场景"
    public static var openAppWhenRun: Bool = false
    public static var isDiscoverable: Bool = false

    @Parameter(title: "Delta")
    public var delta: Int

    public init() {
        self.delta = 1
    }

    public init(delta: Int) {
        self.delta = delta
    }

    public func perform() async throws -> some IntentResult {
        let stops = DaySchedule.stops
        for activity in Activity<DayIslandAttributes>.activities {
            let curX = activity.content.state.logicX
            let curIdx = DaySchedule.nearestStopIndex(at: curX)
            let nextIdx = (curIdx + delta + stops.count) % stops.count
            let nextState = DayIslandAttributes.ContentState(
                logicX: stops[nextIdx].logicX,
                isLiveMode: false,
                updatedAt: Date()
            )
            await activity.update(ActivityContent(state: nextState, staleDate: nil))
        }
        return .result()
    }
}

public struct SyncLiveTimeIntent: LiveActivityIntent {
    public static var title: LocalizedStringResource = "同步像素灵动岛状态"
    public static var description = IntentDescription("根据当前时间自动切换像素灵动岛的场景与穿搭")
    public static var openAppWhenRun: Bool = false
    public static var isDiscoverable: Bool = true

    public init() {}

    public func perform() async throws -> some IntentResult {
        let now = Date()
        let nowX = DaySchedule.logicX(for: now)
        let nextState = DayIslandAttributes.ContentState(
            logicX: nowX,
            isLiveMode: true,
            updatedAt: now
        )
        for activity in Activity<DayIslandAttributes>.activities {
            await activity.update(ActivityContent(state: nextState, staleDate: nil))
        }
        return .result()
    }
}