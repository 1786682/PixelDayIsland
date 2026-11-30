import ActivityKit
import AppIntents
import Foundation

public struct ShiftSceneIntent: LiveActivityIntent {
    public static var title: LocalizedStringResource = "切换作息场景"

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
    public static var title: LocalizedStringResource = "同步真实时间"

    public init() {}

    public func perform() async throws -> some IntentResult {
        let nowX = DaySchedule.logicX(for: Date())
        let nextState = DayIslandAttributes.ContentState(
            logicX: nowX,
            isLiveMode: true,
            updatedAt: Date()
        )
        for activity in Activity<DayIslandAttributes>.activities {
            await activity.update(ActivityContent(state: nextState, staleDate: nil))
        }
        return .result()
    }
}