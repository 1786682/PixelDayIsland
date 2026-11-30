import Foundation

public struct DayStop: Identifiable, Sendable {
    public let id: Int
    public let timeLabel: String
    public let shortTitle: String
    public let logicX: Double
}

public enum DaySchedule {
    public static let logicWidth: Double = 176.0
    public static let logicHeight: Double = 50.0
    public static let pixelWidth: Int = 352
    public static let pixelHeight: Int = 100
    public static let nodes: [Double] = [49, 74, 102, 127]

    public static let stops: [DayStop] = [
        DayStop(id: 0, timeLabel: "07:00", shortTitle: "洗漱",   logicX: 23.0),
        DayStop(id: 1, timeLabel: "08:15", shortTitle: "早地铁", logicX: 61.0),
        DayStop(id: 2, timeLabel: "09:30", shortTitle: "办公室", logicX: 79.0),
        DayStop(id: 3, timeLabel: "12:00", shortTitle: "午休",   logicX: 87.0),
        DayStop(id: 4, timeLabel: "18:30", shortTitle: "晚地铁", logicX: 114.0),
        DayStop(id: 5, timeLabel: "20:30", shortTitle: "打游戏", logicX: 138.0),
        DayStop(id: 6, timeLabel: "22:45", shortTitle: "梦境",   logicX: 165.0)
    ]

    private static let timeKeys: [(Double, Double)] = [
        (0,    420),
        (23,   420),
        (35,   455),
        (44,   480),
        (49,   495),
        (61,   495),
        (74,   570),
        (79,   570),
        (85.5, 705),
        (87,   720),
        (89,   765),
        (92,   870),
        (96,   1020),
        (102,  1110),
        (114,  1110),
        (127,  1230),
        (138,  1230),
        (148,  1290),
        (156,  1365),
        (165,  1365),
        (176,  1410)
    ]

    public static func wrapX(_ x: Double) -> Double {
        let m = x.truncatingRemainder(dividingBy: logicWidth)
        return m < 0 ? m + logicWidth : m
    }

    public static func periodicDelta(from: Double, to: Double) -> Double {
        var d = wrapX(to) - wrapX(from)
        if d > logicWidth * 0.5 { d -= logicWidth }
        if d < -logicWidth * 0.5 { d += logicWidth }
        return d
    }

    public static func minutes(at logicX: Double) -> Double {
        let wx = wrapX(logicX)
        for i in 0..<(timeKeys.count - 1) {
            let (x0, m0) = timeKeys[i]
            let (x1, m1) = timeKeys[i + 1]
            if wx >= x0 && wx <= x1 {
                let t = (x1 == x0) ? 0 : (wx - x0) / (x1 - x0)
                return m0 + (m1 - m0) * t
            }
        }
        return 420
    }

    public static func logicX(for date: Date) -> Double {
        let cal = Calendar.current
        let comp = cal.dateComponents([.hour, .minute], from: date)
        let mins = Double((comp.hour ?? 7) * 60 + (comp.minute ?? 0))
        if mins <= 420 { return 23.0 }
        if mins >= 1410 { return 175.0 }
        for i in 0..<(timeKeys.count - 1) {
            let (x0, m0) = timeKeys[i]
            let (x1, m1) = timeKeys[i + 1]
            if mins >= m0 && mins <= m1 {
                let t = (m1 == m0) ? 0 : (mins - m0) / (m1 - m0)
                return x0 + (x1 - x0) * t
            }
        }
        return 23.0
    }

    public static func formatMinutes(_ mins: Double) -> String {
        let m = Int(mins.rounded()) % 1440
        let hh = m / 60
        let mm = m % 60
        return String(format: "%02d:%02d", hh, mm)
    }

    public static func actIndex(at logicX: Double) -> Int {
        let wx = wrapX(logicX)
        if wx < 49 { return 0 }
        if wx < 74 { return 1 }
        if wx < 102 { return 2 }
        if wx < 127 { return 3 }
        return 4
    }

    public static func outfitName(for act: Int) -> String {
        switch act {
        case 0, 4: return "居家服"
        case 1, 3: return "通勤装"
        default:   return "职场装"
        }
    }

    public static func sceneTitle(at logicX: Double, mins: Double) -> String {
        let wx = wrapX(logicX)
        if wx < 18 { return "早公寓 · 清晨苏醒" }
        if wx < 29 { return "早公寓 · 镜前洗漱" }
        if wx < 40 { return "早公寓 · 咖啡提神" }
        if wx < 49 { return "早公寓 · 推门外出" }
        if wx < 74 { return "早地铁 · 隧道通勤" }
        if wx < 102 {
            if mins >= 705 && mins <= 765 { return "办公室 · 12:00 午休" }
            if mins >= 1020 { return "办公室 · 17:00 加班" }
            return "办公室 · 工位办公"
        }
        if wx < 127 { return "晚地铁 · 星夜归途" }
        if wx < 149 && mins < 1295 { return "夜公寓 · 1小时打游戏" }
        if wx < 156 { return "夜公寓 · 睡前洗漱" }
        return "夜公寓 · 熄灯梦境"
    }

    public static func nearestStopIndex(at logicX: Double) -> Int {
        let wx = wrapX(logicX)
        var bestIdx = 0
        var bestDist = Double.infinity
        for (idx, stop) in stops.enumerated() {
            let d = abs(periodicDelta(from: wx, to: stop.logicX))
            if d < bestDist {
                bestDist = d
                bestIdx = idx
            }
        }
        return bestIdx
    }

    public static func nearestNode(at logicX: Double) -> (node: Int, dist: Double) {
        let wx = wrapX(logicX)
        var best = 49
        var bestD = Double.infinity
        for n in nodes {
            let d = abs(periodicDelta(from: wx, to: n))
            if d < bestD {
                bestD = d
                best = Int(n)
            }
        }
        return (best, bestD)
    }
}