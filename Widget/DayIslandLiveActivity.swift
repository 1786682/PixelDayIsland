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
            let act = DaySchedule.actIndex(at: state.logicX)
            let outfit = DaySchedule.outfitName(for: act)
            let sceneTitle = DaySchedule.sceneTitle(at: state.logicX, mins: mins)

            let startOfDay = Calendar.current.startOfDay(for: state.updatedAt)
            let dayStart = startOfDay.addingTimeInterval(7 * 3600)
            let dayEnd = startOfDay.addingTimeInterval(23.5 * 3600)

            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Text(outfit)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Color(red: 0.68, green: 0.82, blue: 1.0))
                        .lineLimit(1)
                }

                DynamicIslandExpandedRegion(.trailing) {
                    if state.isLiveMode {
                        Text(startOfDay, style: .timer)
                            .monospacedDigit()
                            .font(.system(size: 11.5, weight: .bold))
                            .foregroundStyle(.green)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                    } else {
                        Text(timeStr)
                            .font(.system(size: 12, weight: .bold, design: .monospaced))
                            .foregroundStyle(.white)
                    }
                }

                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing: 6) {
                        HStack {
                            Text(sceneTitle)
                                .font(.system(size: 12.5, weight: .bold))
                                .foregroundStyle(.white)
                                .lineLimit(1)
                            Spacer()
                            Text(state.isLiveMode ? "实时运行中" : "手动预览 · \(timeStr)")
                                .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                                .foregroundStyle(state.isLiveMode ? .green : Color.orange)
                        }

                        if let cg = renderer.makeExpandedIslandCGImage(logicX: state.logicX, timeSec: Date().timeIntervalSinceReferenceDate) {
                            Image(decorative: cg, scale: 1.0)
                                .interpolation(.none)
                                .resizable()
                                .aspectRatio(320.0 / 64.0, contentMode: .fit)
                                .frame(maxWidth: .infinity)
                                .clipShape(Capsule())
                                .overlay(
                                    Capsule()
                                        .strokeBorder(Color.white.opacity(0.14), lineWidth: 0.8)
                                )
                        }

                        if state.isLiveMode {
                            ProgressView(timerInterval: dayStart...dayEnd, countsDown: false) {
                                EmptyView()
                            } currentValueLabel: {
                                EmptyView()
                            }
                            .tint(Color(red: 0.4, green: 0.85, blue: 1.0))
                            .scaleEffect(y: 0.55)
                        }

                        HStack(spacing: 8) {
                            Button(intent: ShiftSceneIntent(delta: -1)) {
                                Label("上一幕", systemImage: "chevron.left")
                                    .font(.system(size: 12, weight: .semibold))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 6)
                                    .background(Color.white.opacity(0.12), in: Capsule())
                            }
                            .buttonStyle(.plain)

                            Button(intent: SyncLiveTimeIntent()) {
                                Label("同步时间", systemImage: "clock.arrow.circlepath")
                                    .font(.system(size: 12, weight: .semibold))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 6)
                                    .background(Color.blue.opacity(0.28), in: Capsule())
                            }
                            .buttonStyle(.plain)

                            Button(intent: ShiftSceneIntent(delta: 1)) {
                                HStack(spacing: 3) {
                                    Text("下一幕")
                                    Image(systemName: "chevron.right")
                                }
                                .font(.system(size: 12, weight: .semibold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 6)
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
                        .font(.system(size: 11.5, weight: .bold))
                        .foregroundStyle(Color(red: 0.72, green: 0.85, blue: 1.0))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                } else {
                    Text(timeStr)
                        .font(.system(size: 12.5, weight: .bold, design: .monospaced))
                        .foregroundStyle(Color(red: 0.72, green: 0.85, blue: 1.0))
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
        let title = DaySchedule.sceneTitle(at: state.logicX, mins: mins)
        let startOfDay = Calendar.current.startOfDay(for: state.updatedAt)
        let dayStart = startOfDay.addingTimeInterval(7 * 3600)
        let dayEnd = startOfDay.addingTimeInterval(23.5 * 3600)

        VStack(spacing: 8) {
            HStack {
                Text(title)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(.white)
                Spacer()
                if state.isLiveMode {
                    Text(startOfDay, style: .timer)
                        .monospacedDigit()
                        .font(.system(size: 14.5, weight: .heavy))
                        .foregroundStyle(Color(red: 0.7, green: 0.85, blue: 1.0))
                } else {
                    Text(timeStr)
                        .font(.system(size: 15, weight: .heavy, design: .monospaced))
                        .foregroundStyle(Color(red: 0.7, green: 0.85, blue: 1.0))
                }
            }

            if let cg = renderer.makeExpandedIslandCGImage(logicX: state.logicX, timeSec: Date().timeIntervalSinceReferenceDate) {
                Image(decorative: cg, scale: 1.0)
                    .interpolation(.none)
                    .resizable()
                    .aspectRatio(320.0 / 64.0, contentMode: .fit)
                    .frame(maxWidth: .infinity)
                    .clipShape(Capsule())
            }

            if state.isLiveMode {
                ProgressView(timerInterval: dayStart...dayEnd, countsDown: false) {
                    EmptyView()
                } currentValueLabel: {
                    EmptyView()
                }
                .tint(Color.cyan)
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