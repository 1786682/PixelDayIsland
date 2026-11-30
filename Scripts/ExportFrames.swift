import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

func savePNG(_ image: CGImage, to url: URL) {
    guard let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
        fatalError("Cannot create PNG destination: \(url)")
    }
    CGImageDestinationAddImage(dest, image, nil)
    if !CGImageDestinationFinalize(dest) {
        fatalError("Failed to write PNG: \(url)")
    }
}

let outDir = URL(fileURLWithPath: "BuildAssets")
try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)

let renderer = PixelSceneRenderer()

// 为 7 个作息节点挑选最明显、最流畅的 4 帧动作采样时间点
let frameTimesPerStop: [[Double]] = [
    [0.00, 0.25, 0.50, 0.75], // 0: 07:00 洗漱刷牙+流水+泡泡
    [0.00, 0.40, 0.80, 1.20], // 1: 08:15 早地铁晃动+拉环+隧道流光+音符
    [0.00, 0.22, 0.44, 0.72], // 2: 09:30 办公室敲键盘+屏幕代码+猫眨眼
    [0.00, 0.42, 0.84, 1.26], // 3: 12:00 办公室椅子午休呼吸+Zzz+充电格
    [0.00, 0.35, 0.70, 1.05], // 4: 18:30 晚地铁霓虹高楼滚动+灵蝶扇翅
    [0.00, 0.22, 0.44, 0.66], // 5: 20:30 打游戏按手柄+飞船发射弹幕
    [0.00, 0.68, 1.36, 2.04]  // 6: 22:45 梦境灵蝶绕弯月360度环飞+Zzz
]

for (idx, stop) in DaySchedule.stops.enumerated() {
    let times = frameTimesPerStop[idx]
    for (f, t) in times.enumerated() {
        if let expCG = renderer.makeExpandedIslandCGImage(logicX: stop.logicX, timeSec: t) {
            savePNG(expCG, to: outDir.appendingPathComponent("stop\(idx)_f\(f).png"))
        }
        if let avaCG = renderer.makeCompactAvatarCGImage(logicX: stop.logicX, timeSec: t) {
            savePNG(avaCG, to: outDir.appendingPathComponent("avatar\(idx)_f\(f).png"))
        }
    }
}
print("Exported 56 animated pixel PNG frames.")