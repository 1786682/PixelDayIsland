import ActivityKit
import SwiftUI

struct ContentView: View {
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var state = IslandEngineState()
    @State private var dragStartX: Double = 23.0
    @State private var lastDragX: CGFloat = 0
    @State private var statusMessage: String = "点击下方开启系统灵动岛，实时模式下时间将在桌面每秒跳动"
    @State private var activeActivityId: String?

    private let timer = Timer.publish(every: 10, on: .main, in: .common).autoconnect()

    var body: some View {
        let mins = DaySchedule.minutes(at: state.logicX)
        let timeStr = DaySchedule.formatMinutes(mins)
        let sceneTitle = DaySchedule.sceneTitle(at: state.logicX, mins: mins)
        let actIdx = DaySchedule.actIndex(at: state.logicX)
        let outfit = DaySchedule.outfitName(for: actIdx)
        let nodeInfo = DaySchedule.nearestNode(at: state.logicX)

        ZStack {
            Color(red: 0.035, green: 0.045, blue: 0.07).ignoresSafeArea()

            VStack(spacing: 18) {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(sceneTitle)
                            .font(.system(size: 18, weight: .bold))
                            .foregroundStyle(.white)
                        Text("穿搭：\(outfit) · 节点 x=\(nodeInfo.node)")
                            .font(.system(size: 12, design: .monospaced))
                            .foregroundStyle(nodeInfo.dist < 2.6 ? Color.pink : Color.gray)
                    }
                    Spacer()
                    Text(timeStr)
                        .font(.system(size: 24, weight: .heavy, design: .monospaced))
                        .foregroundStyle(Color(red: 0.68, green: 0.84, blue: 1.0))
                }
                .padding(.horizontal, 4)

                GeometryReader { geo in
                    ZStack {
                        PixelIslandMetalView(state: state)
                            .clipShape(Capsule())
                            .overlay(
                                Capsule()
                                    .strokeBorder(Color.white.opacity(0.18), lineWidth: 1.5)
                            )
                            .shadow(color: Color.blue.opacity(0.18), radius: 22, y: 10)

                        let sx = geo.size.width / DaySchedule.logicWidth
                        let sy = geo.size.height / DaySchedule.logicHeight
                        ForEach([-DaySchedule.logicWidth, 0.0, DaySchedule.logicWidth], id: \.self) { shift in
                            let cx = (state.logicX + shift) * sx
                            let cy = (25.0 + Double(state.dragTiltY)) * sy + 18.2 * Double(state.stretch.y) * sy
                            if cx > -40 && cx < geo.size.width + 40 {
                                Text(timeStr)
                                    .font(.system(size: max(10, 3.0 * sy), weight: .bold, design: .monospaced))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 2)
                                    .background(Color(red: 0.04, green: 0.05, blue: 0.09).opacity(0.88), in: Capsule())
                                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.35), lineWidth: 0.8))
                                    .position(x: cx, y: cy)
                            }
                        }
                    }
                    .clipShape(Capsule())
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { value in
                                if !state.isDragging {
                                    state.isDragging = true
                                    state.isLiveMode = false
                                    state.autoPlay = false
                                    state.targetX = nil
                                    dragStartX = state.logicX
                                    lastDragX = value.location.x
                                }
                                let scale = geo.size.width / DaySchedule.logicWidth
                                let stepPx = value.location.x - lastDragX
                                lastDragX = value.location.x
                                state.logicX = DaySchedule.wrapX(dragStartX + value.translation.width / scale)
                                state.vx = (stepPx / scale) * 35.0
                                let stretchAmt = Float(min(0.22, abs(stepPx) * 0.008))
                                state.stretch = SIMD2<Float>(1.0 + stretchAmt, 1.0 - stretchAmt * 0.65)
                                state.dragTiltY = Float(max(-0.9, min(0.9, value.translation.height * 0.025)))
                            }
                            .onEnded { _ in
                                state.isDragging = false
                                state.dragTiltY = 0
                                state.vStretch.x -= Float(state.vx * 0.04)
                                state.vStretch.y += Float(state.vx * 0.03)
                                Task { await pushToLiveActivity() }
                            }
                    )
                }
                .aspectRatio(176.0 / 50.0, contentMode: .fit)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(DaySchedule.stops) { stop in
                            let isActive = DaySchedule.nearestStopIndex(at: state.logicX) == stop.id
                            Button {
                                state.isLiveMode = false
                                state.autoPlay = false
                                state.targetX = stop.logicX
                                state.vStretch.x += 1.4
                                state.vStretch.y -= 1.0
                                Task { await pushToLiveActivity(explicitX: stop.logicX) }
                            } label: {
                                Text("\(stop.timeLabel) \(stop.shortTitle)")
                                    .font(.system(size: 12.5, weight: .semibold))
                                    .foregroundStyle(isActive ? .white : Color.white.opacity(0.75))
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 7)
                                    .background(isActive ? Color.blue.opacity(0.35) : Color.white.opacity(0.06), in: Capsule())
                                    .overlay(Capsule().strokeBorder(isActive ? Color.blue.opacity(0.75) : Color.white.opacity(0.12), lineWidth: 1))
                            }
                        }
                    }
                }

                VStack(spacing: 12) {
                    HStack(spacing: 10) {
                        Button {
                            Task { await startOrUpdateLiveActivity() }
                        } label: {
                            Label(activeActivityId == nil ? "开启桌面灵动岛" : "刷新桌面灵动岛", systemImage: "sparkles")
                                .font(.system(size: 14, weight: .bold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(Color.blue, in: RoundedRectangle(cornerRadius: 12))
                                .foregroundStyle(.white)
                        }

                        Button {
                            state.isLiveMode = true
                            state.autoPlay = false
                            state.targetX = nil
                            state.logicX = DaySchedule.logicX(for: Date())
                            Task { await pushToLiveActivity() }
                            statusMessage = "已同步真实时间：桌面灵动岛时钟将每秒实时走动"
                        } label: {
                            Label(state.isLiveMode ? "实时时间同步中" : "同步真实时间", systemImage: "clock.fill")
                                .font(.system(size: 13.5, weight: .semibold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(state.isLiveMode ? Color.green.opacity(0.28) : Color.white.opacity(0.1), in: RoundedRectangle(cornerRadius: 12))
                                .foregroundStyle(state.isLiveMode ? Color.green : .white)
                        }
                    }

                    HStack {
                        Button {
                            state.autoPlay.toggle()
                            if state.autoPlay { state.isLiveMode = false }
                        } label: {
                            Text(state.autoPlay ? "⏸ 暂停自动巡航" : "▶ 演示自动巡航")
                                .font(.system(size: 12.5, weight: .medium))
                                .foregroundStyle(.cyan)
                        }
                        Spacer()
                        Text("轨道 X: \(String(format: "%.1f", state.logicX)) / 176")
                            .font(.system(size: 12, design: .monospaced))
                            .foregroundStyle(.gray)
                    }

                    Text(statusMessage)
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(14)
                .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 16))
            }
            .padding(16)
        }
        .onAppear {
            syncFromExistingActivity()
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                syncFromExistingActivity()
            }
        }
        .onReceive(timer) { _ in
            if state.isLiveMode {
                Task { await pushToLiveActivity() }
            }
        }
    }

    private func syncFromExistingActivity() {
        if let act = Activity<DayIslandAttributes>.activities.first {
            activeActivityId = act.id
            let st = act.content.state
            state.isLiveMode = st.isLiveMode
            state.logicX = st.isLiveMode ? DaySchedule.logicX(for: Date()) : st.logicX
        }
    }

    private func startOrUpdateLiveActivity() async {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            statusMessage = "请先在 iPhone 设置中开启本 App 的「实时活动」权限"
            return
        }
        let targetX = state.isLiveMode ? DaySchedule.logicX(for: Date()) : state.logicX
        let contentState = DayIslandAttributes.ContentState(
            logicX: targetX,
            isLiveMode: state.isLiveMode,
            updatedAt: Date()
        )
        if let existing = Activity<DayIslandAttributes>.activities.first {
            await existing.update(ActivityContent(state: contentState, staleDate: nil))
            activeActivityId = existing.id
            statusMessage = "灵动岛已更新！长按顶部药丸展开，或点同步时间看每秒跳动"
        } else {
            do {
                let act = try Activity.request(
                    attributes: DayIslandAttributes(),
                    content: ActivityContent(state: contentState, staleDate: nil),
                    pushType: nil
                )
                activeActivityId = act.id
                statusMessage = "灵动岛已开启！长按顶部可展开大视图"
            } catch {
                statusMessage = "开启失败：\(error.localizedDescription)"
            }
        }
    }

    private func pushToLiveActivity(explicitX: Double? = nil) async {
        let targetX = explicitX ?? (state.isLiveMode ? DaySchedule.logicX(for: Date()) : state.logicX)
        let contentState = DayIslandAttributes.ContentState(
            logicX: targetX,
            isLiveMode: state.isLiveMode,
            updatedAt: Date()
        )
        for act in Activity<DayIslandAttributes>.activities {
            await act.update(ActivityContent(state: contentState, staleDate: nil))
            activeActivityId = act.id
        }
    }
}