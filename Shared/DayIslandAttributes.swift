import ActivityKit
import Foundation

public struct DayIslandAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        public var logicX: Double
        public var isLiveMode: Bool
        public var updatedAt: Date

        public init(logicX: Double, isLiveMode: Bool, updatedAt: Date = Date()) {
            self.logicX = logicX
            self.isLiveMode = isLiveMode
            self.updatedAt = updatedAt
        }
    }

    public var title: String

    public init(title: String = "昼夜作息岛") {
        self.title = title
    }
}