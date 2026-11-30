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
            let timeStr = DaySchedule.formatMinutes(mins)
            let startOfDay = Calendar.current.startOfDay(for: state.updatedAt)

            return DynamicIsland {
                // 展开态：只展示全宽像素全景胶囊 + 球底时间胶囊 + 底部快捷切幕按钮
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing: 8) {
                        if let cg = renderer.makeExpandedIslandCGImage(logicX: state.logicX, timeSec: Date().timeIntervalSinceReferenceDate) {
                            ZStack(alignment: .bottom) {
                                Image(decorative: cg, scale: 1.0)
                                    .interpolation(.none)
                                    .resizable()
                                    .aspectRatio(352.0 / 100.0, contentMode: .fit)
                                    .frame(maxWidth: .infinity)
                                    .clipShape(Capsule())
                                    .overlay(
                                        Capsule()
                                            .strokeBorder(Color.white.opacity(0.18), lineWidth: 1)
                                    )

                                Group {
                                    if state.isLiveMode {
                                        Text(startOfDay, style: .timer)
                                            .monospacedDigit()
                                            .lineLimit(1)
                                            .minimumScaleFactor(0.8)
                                    } else {
                                        Text(timeStr)
                                            .monospacedDigit()
                                    }
                                }
                                .font(.system(size: 10.5, weight: .bold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 2)
                                .background(Color.black.opacity(0.78), in: Capsule())
                                .overlay(Capsule().strokeBorder(Color.white.opacity(0.25), lineWidth: 0.6))
                                .padding(.bottom, 4)
                            }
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
                                Label("同步时间", systemImage: "clock.arrow.circlepath")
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
                if let cg = renderer.makeCompactAvatarCGImage(logicX: state.logicX, timeSec: Date().timeIntervalSinceReferenceDate) {
                    Image(decorative: cg, scale: 1.0)
                        .interpolation(.none)
                        .resizable()
                        .frame(width: 22, height: 22)
                        .clipShape(Circle())
                }
            } compactTrailing: {
                if state.isLiveMode {
                    Text(startOfDay, style: .timer)
                        .monospacedDigit()
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(Color(red: 0.72, green: 0.85, blue: 1.0))
                        .multilineTextAlignment(.trailing)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .frame(width: 50, alignment: .trailing)
                } else {
                    Text(timeStr)
                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                        .foregroundStyle(Color(red: 0.72, green: 0.85, blue: 1.0))
                        .frame(width: 40, alignment: .trailing)
                }
            } minimal: {
                if let cg = renderer.makeCompactAvatarCGImage(logicX: state.logicX, timeSec: Date().timeIntervalSinceReferenceDate) {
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
        let timeStr = DaySchedule.formatMinutes(mins)
        let startOfDay = Calendar.current.startOfDay(for: state.updatedAt)

        VStack(spacing: 8) {
            if let cg = renderer.makeExpandedIslandCGImage(logicX: state.logicX, timeSec: Date().timeIntervalSinceReferenceDate) {
                ZStack(alignment: .bottom) {
                    Image(decorative: cg, scale: 1.0)
                        .interpolation(.none)
                        .resizable()
                        .aspectRatio(352.0 / 100.0, contentMode: .fit)
                        .frame(maxWidth: .infinity)
                        .clipShape(Capsule())

                    Group {
                        if state.isLiveMode {
                            Text(startOfDay, style: .timer).monospacedDigit()
                        } else {
                            Text(timeStr).monospacedDigit()
                        }
                    }
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(Color.black.opacity(0.78), in: Capsule())
                    .padding(.bottom, 4)
                }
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
                    Text("🕒 同步时间")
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