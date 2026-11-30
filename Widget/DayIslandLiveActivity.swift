import ActivityKit
import AppIntents
import CoreText
import SwiftUI
import WidgetKit

private enum PixelFontLoader {
    static let registered: Bool = {
        for i in 0..<7 {
            for prefix in ["stop", "avatar"] {
                if let url = Bundle.main.url(forResource: "\(prefix)\(i)", withExtension: "ttf") {
                    CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
                }
            }
        }
        return true
    }()
}

@main
struct PixelDayIslandWidgetBundle: WidgetBundle {
    init() {
        _ = PixelFontLoader.registered
    }
    var body: some Widget {
        DayIslandLiveActivity()
    }
}

private func compactStatusInfo(logicX: Double, mins: Double) -> (text: String, color: Color) {
    let wx = DaySchedule.wrapX(logicX)
    if wx < 18 { return ("早起中", Color(red: 1.0, green: 0.82, blue: 0.45)) }
    if wx < 29 { return ("洗漱中", Color(red: 0.42, green: 0.92, blue: 1.0)) }
    if wx < 40 { return ("喝咖啡", Color(red: 1.0, green: 0.80, blue: 0.40)) }
    if wx < 49 { return ("出门中", Color(red: 1.0, green: 0.68, blue: 0.42)) }
    if wx < 74 { return ("早地铁", Color(red: 0.45, green: 0.88, blue: 1.0)) }
    if wx < 102 {
        if mins >= 705 && mins <= 765 { return ("午休中", Color(red: 0.48, green: 0.95, blue: 0.62)) }
        if mins >= 1020 { return ("加班中", Color(red: 1.0, green: 0.45, blue: 0.52)) }
        return ("办公中", Color(red: 0.65, green: 0.84, blue: 1.0))
    }
    if wx < 127 { return ("晚地铁", Color(red: 0.78, green: 0.58, blue: 1.0)) }
    if wx < 149 && mins < 1295 { return ("打游戏", Color(red: 1.0, green: 0.52, blue: 0.86)) }
    if wx < 156 { return ("准备睡", Color(red: 0.64, green: 0.72, blue: 1.0)) }
    return ("梦境中", Color(red: 0.68, green: 0.88, blue: 1.0))
}

struct DayIslandLiveActivity: Widget {
    private let renderer = PixelSceneRenderer()

    var body: some WidgetConfiguration {
        ActivityConfiguration(for: DayIslandAttributes.self) { context in
            LockScreenBannerView(state: context.state, renderer: renderer)
                .activityBackgroundTint(Color(red: 0.05, green: 0.07, blue: 0.12))
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            let _ = PixelFontLoader.registered
            let state = context.state
            let mins = DaySchedule.minutes(at: state.logicX)
            let status = compactStatusInfo(logicX: state.logicX, mins: mins)
            let stopIdx = DaySchedule.nearestStopIndex(at: state.logicX)
            let animRange = state.updatedAt...state.updatedAt.addingTimeInterval(28_800)

            return DynamicIsland {
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing: 8) {
                        ZStack {
                            // 底层兜底静态图
                            if let cg = renderer.makeExpandedIslandCGImage(logicX: state.logicX, timeSec: state.updatedAt.timeIntervalSinceReferenceDate) {
                                Image(decorative: cg, scale: 1.0)
                                    .interpolation(.none)
                                    .resizable()
                                    .aspectRatio(352.0 / 100.0, contentMode: .fit)
                                    .frame(maxWidth: .infinity)
                            }

                            // 顶层：系统级 timer 驱动 sbix 彩色像素字体，1fps 持续循环动画！
                            Text(timerInterval: animRange, countsDown: false, showsHours: false)
                                .font(.custom("PixelStop\(stopIdx)", size: 94))
                                .lineLimit(1)
                                .minimumScaleFactor(0.45)
                                .environment(\.locale, Locale(identifier: "en_US_POSIX"))
                                .frame(maxWidth: .infinity)
                        }
                        .aspectRatio(352.0 / 100.0, contentMode: .fit)
                        .clipShape(Capsule())
                        .overlay(
                            Capsule()
                                .strokeBorder(Color.white.opacity(0.16), lineWidth: 0.9)
                        )

                        HStack(spacing: 8) {
                            Button(intent: ShiftSceneIntent(delta: -1)) {
                                Label("上一幕", systemImage: "chevron.left")
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 5)
                                    .background(Color.white.opacity(0.12), in: Capsule())
                            }
                            .buttonStyle(.plain)

                            Button(intent: SyncLiveTimeIntent()) {
                                Label("同步状态", systemImage: "arrow.triangle.2.circlepath")
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 5)
                                    .background(Color.blue.opacity(0.28), in: Capsule())
                            }
                            .buttonStyle(.plain)

                            Button(intent: ShiftSceneIntent(delta: 1)) {
                                HStack(spacing: 3) {
                                    Text("下一幕")
                                    Image(systemName: "chevron.right")
                                }
                                .font(.system(size: 11.5, weight: .semibold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 5)
                                .background(Color.white.opacity(0.12), in: Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                        .foregroundStyle(.white)
                    }
                    .padding(.top, 2)
                }
            } compactLeading: {
                ZStack {
                    if let cg = renderer.makeCompactAvatarCGImage(logicX: state.logicX, timeSec: state.updatedAt.timeIntervalSinceReferenceDate) {
                        Image(decorative: cg, scale: 1.0)
                            .interpolation(.none)
                            .resizable()
                            .frame(width: 22, height: 22)
                    }
                    Text(timerInterval: animRange, countsDown: false, showsHours: false)
                        .font(.custom("PixelAvatar\(stopIdx)", size: 22))
                        .lineLimit(1)
                        .environment(\.locale, Locale(identifier: "en_US_POSIX"))
                        .frame(width: 22, height: 22)
                }
                .frame(width: 22, height: 22)
                .clipShape(Circle())
            } compactTrailing: {
                Text(status.text)
                    .font(.system(size: 11.5, weight: .bold))
                    .foregroundStyle(status.color)
                    .lineLimit(1)
                    .fixedSize()
            } minimal: {
                ZStack {
                    if let cg = renderer.makeCompactAvatarCGImage(logicX: state.logicX, timeSec: state.updatedAt.timeIntervalSinceReferenceDate) {
                        Image(decorative: cg, scale: 1.0)
                            .interpolation(.none)
                            .resizable()
                            .frame(width: 22, height: 22)
                    }
                    Text(timerInterval: animRange, countsDown: false, showsHours: false)
                        .font(.custom("PixelAvatar\(stopIdx)", size: 22))
                        .lineLimit(1)
                        .environment(\.locale, Locale(identifier: "en_US_POSIX"))
                        .frame(width: 22, height: 22)
                }
                .frame(width: 22, height: 22)
                .clipShape(Circle())
            }
        }
    }
}

private struct LockScreenBannerView: View {
    let state: DayIslandAttributes.ContentState
    let renderer: PixelSceneRenderer

    var body: some View {
        let _ = PixelFontLoader.registered
        let mins = DaySchedule.minutes(at: state.logicX)
        let status = compactStatusInfo(logicX: state.logicX, mins: mins)
        let stopIdx = DaySchedule.nearestStopIndex(at: state.logicX)
        let animRange = state.updatedAt...state.updatedAt.addingTimeInterval(28_800)

        VStack(spacing: 8) {
            HStack {
                Text(DaySchedule.sceneTitle(at: state.logicX, mins: mins))
                    .font(.system(size: 13.5, weight: .bold))
                    .foregroundStyle(.white)
                Spacer()
                Text(status.text)
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundStyle(status.color)
            }

            ZStack {
                if let cg = renderer.makeExpandedIslandCGImage(logicX: state.logicX, timeSec: state.updatedAt.timeIntervalSinceReferenceDate) {
                    Image(decorative: cg, scale: 1.0)
                        .interpolation(.none)
                        .resizable()
                        .aspectRatio(352.0 / 100.0, contentMode: .fit)
                        .frame(maxWidth: .infinity)
                }
                Text(timerInterval: animRange, countsDown: false, showsHours: false)
                    .font(.custom("PixelStop\(stopIdx)", size: 94))
                    .lineLimit(1)
                    .minimumScaleFactor(0.45)
                    .environment(\.locale, Locale(identifier: "en_US_POSIX"))
                    .frame(maxWidth: .infinity)
            }
            .aspectRatio(352.0 / 100.0, contentMode: .fit)
            .clipShape(Capsule())

            HStack(spacing: 8) {
                Button(intent: ShiftSceneIntent(delta: -1)) {
                    Text("◀ 上一幕")
                        .font(.system(size: 12, weight: .semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 5)
                        .background(Color.white.opacity(0.12), in: Capsule())
                }
                .buttonStyle(.plain)

                Button(intent: SyncLiveTimeIntent()) {
                    Text("🔄 同步状态")
                        .font(.system(size: 12, weight: .semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 5)
                        .background(Color.blue.opacity(0.28), in: Capsule())
                }
                .buttonStyle(.plain)

                Button(intent: ShiftSceneIntent(delta: 1)) {
                    Text("下一幕 ▶")
                        .font(.system(size: 12, weight: .semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 5)
                        .background(Color.white.opacity(0.12), in: Capsule())
                }
                .buttonStyle(.plain)
            }
            .foregroundStyle(.white)
        }
        .padding(14)
    }
}