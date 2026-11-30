import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

@main
struct ExportFramesMain {
    static func savePNG(_ image: CGImage, to url: URL) {
        guard let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
            fatalError("Cannot create PNG destination: \(url)")
        }
        CGImageDestinationAddImage(dest, image, nil)
        if !CGImageDestinationFinalize(dest) {
            fatalError("Failed to write PNG: \(url)")
        }
    }

    static func main() throws {
        let outDir = URL(fileURLWithPath: "BuildAssets")
        try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)

        let renderer = PixelSceneRenderer()
        let frameTimesPerStop: [[Double]] = [
            [0.00, 0.25, 0.50, 0.75],
            [0.00, 0.40, 0.80, 1.20],
            [0.00, 0.22, 0.44, 0.72],
            [0.00, 0.42, 0.84, 1.26],
            [0.00, 0.35, 0.70, 1.05],
            [0.00, 0.22, 0.44, 0.66],
            [0.00, 0.68, 1.36, 2.04]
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
    }
}