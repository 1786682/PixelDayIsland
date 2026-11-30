import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

@main
struct PixelDayIslandWidgetBundle: WidgetBundle {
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
            let state = context.state
            let mins = DaySchedule.minutes(at: state.logicX)
            let status = compactStatusInfo(logicX: state.logicX, mins: mins)
            let animId = "\(Int(state.logicX.rounded()))_\(Int(state.updatedAt.timeIntervalSince1970))"

            return DynamicIsland {
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing: 8) {
                        if let cg = renderer.makeExpandedIslandCGImage(logicX: state.logicX, timeSec: state.updatedAt.timeIntervalSinceReferenceDate) {
                            Image(decorative: cg, scale: 1.0)
                                .interpolation(.none)
                                .resizable()
                                .aspectRatio(352.0 / 100.0, contentMode: .fit)
                                .frame(maxWidth: .infinity)
                                .clipShape(Capsule())
                                .overlay(
                                    Capsule()
                                        .strokeBorder(Color.white.opacity(0.16), lineWidth: 0.9)
                                )
                                .id(animId)
                                .transition(
                                    .asymmetric(
                                        insertion: .opacity.combined(with: .scale(scale: 0.94)),
                                        removal: .opacity
                                    )
                                )
                                .animation(.spring(duration: 1.4, bounce: 0.25), value: animId)
                        }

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
                if let cg = renderer.makeCompactAvatarCGImage(logicX: state.logicX, timeSec: state.updatedAt.timeIntervalSinceReferenceDate) {
                    Image(decorative: cg, scale: 1.0)
                        .interpolation(.none)
                        .resizable()
                        .frame(width: 22, height: 22)
                        .clipShape(Circle())
                        .id(animId)
                        .transition(.scale(scale: 0.75).combined(with: .opacity))
                        .animation(.spring(duration: 1.0, bounce: 0.3), value: animId)
                }
            } compactTrailing: {
                Text(status.text)
                    .font(.system(size: 11.5, weight: .bold))
                    .foregroundStyle(status.color)
                    .lineLimit(1)
                    .fixedSize()
                    .contentTransition(.interpolate)
                    .animation(.easeInOut(duration: 0.9), value: status.text)
            } minimal: {
                if let cg = renderer.makeCompactAvatarCGImage(logicX: state.logicX, timeSec: state.updatedAt.timeIntervalSinceReferenceDate) {
                    Image(decorative: cg, scale: 1.0)
                        .interpolation(.none)
                        .resizable()
                        .frame(width: 22, height: 22)
                        .clipShape(Circle())
                }
            }
        }
    }
}

private struct LockScreenBannerView: View {
    let state: DayIslandAttributes.ContentState
    let renderer: PixelSceneRenderer

    var body: some View {
        let mins = DaySchedule.minutes(at: state.logicX)
        let status = compactStatusInfo(logicX: state.logicX, mins: mins)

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

            if let cg = renderer.makeExpandedIslandCGImage(logicX: state.logicX, timeSec: state.updatedAt.timeIntervalSinceReferenceDate) {
                Image(decorative: cg, scale: 1.0)
                    .interpolation(.none)
                    .resizable()
                    .aspectRatio(352.0 / 100.0, contentMode: .fit)
                    .frame(maxWidth: .infinity)
                    .clipShape(Capsule())
            }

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