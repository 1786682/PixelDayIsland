import CoreGraphics
import Foundation

public final class PixelSceneRenderer {
    public static let PW = DaySchedule.pixelWidth   // 352
    public static let PH = DaySchedule.pixelHeight  // 100
    public static let groundY = 86

    public var outAlbedo = [UInt8](repeating: 0, count: PW * PH * 4)
    public var outEmit   = [UInt8](repeating: 0, count: PW * PH * 4)
    public var inAlbedo  = [UInt8](repeating: 0, count: PW * PH * 4)
    public var inEmit    = [UInt8](repeating: 0, count: PW * PH * 4)

    public init() {}

    private struct RGB {
        var r: UInt8
        var g: UInt8
        var b: UInt8
    }

    private struct Outfit {
        let top: RGB
        let accent: RGB
        let pants: RGB
        let shoes: RGB
        let hasTie: Bool
    }

    private static let bayer4: [[Int]] = [
        [ 0,  8,  2, 10],
        [12,  4, 14,  6],
        [ 3, 11,  1,  9],
        [15,  7, 13,  5]
    ]

    private static let outfits: [Outfit] = [
        Outfit(top: RGB(r: 244, g: 192, b: 108), accent: RGB(r: 255, g: 236, b: 196),
               pants: RGB(r: 92, g: 138, b: 188), shoes: RGB(r: 226, g: 204, b: 176), hasTie: false),
        Outfit(top: RGB(r: 78, g: 166, b: 224), accent: RGB(r: 232, g: 244, b: 255),
               pants: RGB(r: 46, g: 68, b: 128), shoes: RGB(r: 240, g: 245, b: 255), hasTie: false),
        Outfit(top: RGB(r: 234, g: 240, b: 252), accent: RGB(r: 64, g: 96, b: 178),
               pants: RGB(r: 44, g: 54, b: 88), shoes: RGB(r: 74, g: 62, b: 66), hasTie: true)
    ]

    private let cNeonPink   = RGB(r: 255, g: 84,  b: 198)
    private let cNeonCyan   = RGB(r: 64,  g: 236, b: 255)
    private let cNeonGold   = RGB(r: 255, g: 214, b: 88)
    private let cOrangeCat  = RGB(r: 255, g: 148, b: 52)
    private let cRedAlert   = RGB(r: 255, g: 62,  b: 82)
    private let cGreenFull  = RGB(r: 72,  g: 245, b: 132)
    private let cVioletStar = RGB(r: 188, g: 122, b: 255)
    private let cButterCyan = RGB(r: 130, g: 248, b: 255)
    private let cMoonGold   = RGB(r: 255, g: 236, b: 154)
    private let cCloudTint  = RGB(r: 175, g: 192, b: 255)
    private let cWhite      = RGB(r: 255, g: 255, b: 255)

    private let cHairBase   = RGB(r: 164, g: 104, b: 72)
    private let cHairHi     = RGB(r: 224, g: 166, b: 122)
    private let cHairSh     = RGB(r: 106, g: 62,  b: 44)
    private let cHairOut    = RGB(r: 142, g: 144, b: 152)
    private let cSkinBase   = RGB(r: 252, g: 214, b: 184)
    private let cSkinSh     = RGB(r: 228, g: 174, b: 144)
    private let cSkinOut    = RGB(r: 194, g: 194, b: 200)
    private let cEyeDark    = RGB(r: 36,  g: 32,  b: 62)

    @inline(__always)
    private func clear(_ buf: inout [UInt8], _ r: UInt8, _ g: UInt8, _ b: UInt8, _ a: UInt8) {
        var i = 0
        while i < buf.count {
            buf[i] = r; buf[i + 1] = g; buf[i + 2] = b; buf[i + 3] = a
            i += 4
        }
    }

    @inline(__always)
    private func setPx(_ buf: inout [UInt8], _ x: Int, _ y: Int, _ c: RGB, _ a: UInt8 = 0, _ blend: Double = 1.0) {
        if y < 0 || y >= Self.PH { return }
        var ix = x % Self.PW
        if ix < 0 { ix += Self.PW }
        let idx = (y * Self.PW + ix) * 4
        if blend >= 1.0 {
            buf[idx] = c.r; buf[idx + 1] = c.g; buf[idx + 2] = c.b
            buf[idx + 3] = a
        } else if blend > 0 {
            let inv = 1.0 - blend
            buf[idx]     = UInt8(min(255, Double(buf[idx])     * inv + Double(c.r) * blend))
            buf[idx + 1] = UInt8(min(255, Double(buf[idx + 1]) * inv + Double(c.g) * blend))
            buf[idx + 2] = UInt8(min(255, Double(buf[idx + 2]) * inv + Double(c.b) * blend))
            if a > buf[idx + 3] { buf[idx + 3] = a }
        }
    }

    private func fillRect(_ buf: inout [UInt8], _ x: Int, _ y: Int, _ w: Int, _ h: Int, _ c: RGB, _ a: UInt8 = 0, _ blend: Double = 1.0) {
        guard w > 0, h > 0 else { return }
        for dy in 0..<h {
            for dx in 0..<w {
                setPx(&buf, x + dx, y + dy, c, a, blend)
            }
        }
    }

    private func rectDual(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ outC: RGB, _ inC: RGB, fg: Bool = false) {
        let a: UInt8 = fg ? 255 : 0
        fillRect(&outAlbedo, x, y, w, h, outC, a)
        fillRect(&inAlbedo,  x, y, w, h, inC,  a)
    }

    private func pxDual(_ x: Int, _ y: Int, _ outC: RGB, _ inC: RGB, fg: Bool = false) {
        let a: UInt8 = fg ? 255 : 0
        setPx(&outAlbedo, x, y, outC, a)
        setPx(&inAlbedo,  x, y, inC,  a)
    }

    private func emitIn(_ x: Int, _ y: Int, _ c: RGB, _ blend: Double = 1.0) {
        setPx(&inEmit, x, y, c, 255, blend)
    }

    private func emitInRect(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ c: RGB, _ blend: Double = 1.0) {
        guard w > 0, h > 0 else { return }
        for dy in 0..<h {
            for dx in 0..<w {
                emitIn(x + dx, y + dy, c, blend)
            }
        }
    }

    private func toGray(_ c: RGB, _ scale: Double = 1.0) -> RGB {
        let l = UInt8(min(255.0, (Double(c.r) * 0.3 + Double(c.g) * 0.59 + Double(c.b) * 0.11) * scale))
        return RGB(r: l, g: l, b: UInt8(min(255, Int(l) + 4)))
    }

    private func shade(_ c: RGB, _ k: Double) -> RGB {
        RGB(
            r: UInt8(min(255, max(0, Int(Double(c.r) * k)))),
            g: UInt8(min(255, max(0, Int(Double(c.g) * k)))),
            b: UInt8(min(255, max(0, Int(Double(c.b) * k))))
        )
    }

    private func outfitIndex(for act: Int) -> Int {
        switch act {
        case 0, 4: return 0
        case 1, 3: return 1
        default:   return 2
        }
    }

    public func render(logicX: Double, timeSec: Double, isMoving: Bool, walkPhase: Double) {
        clear(&outAlbedo, 20, 22, 26, 0)
        clear(&outEmit,   0, 0, 0, 255)
        clear(&inAlbedo,  18, 16, 36, 0)
        clear(&inEmit,    0, 0, 0, 255)

        let mins = DaySchedule.minutes(at: logicX)
        let currentAct = DaySchedule.actIndex(at: logicX)
        let lampsOn = mins >= 1020
        let isLunchNap = mins >= 705 && mins <= 765
        let lightsOff = mins >= 1365
        let isGaming = mins >= 1230 && mins < 1295

        // 第1幕: 早公寓 (百叶窗 + SMF霓虹画 + 洗漱台 + 咖啡 + 动态开门)
        rectDual(0, 0, 98, Self.groundY, RGB(r: 38, g: 41, b: 48), RGB(r: 54, g: 42, b: 80))
        rectDual(0, 80, 98, 6, RGB(r: 50, g: 52, b: 58), RGB(r: 84, g: 60, b: 94))
        rectDual(6, 84, 28, 2, RGB(r: 76, g: 78, b: 84), RGB(r: 164, g: 88, b: 138))

        rectDual(5, 13, 20, 30, RGB(r: 46, g: 50, b: 58), RGB(r: 62, g: 52, b: 92), fg: true)
        rectDual(7, 15, 16, 26, RGB(r: 34, g: 38, b: 46), RGB(r: 42, g: 34, b: 70))
        for sy in stride(from: 16, through: 38, by: 3) {
            rectDual(7, sy, 16, 2, RGB(r: 84, g: 88, b: 96), RGB(r: 255, g: 224, b: 156))
            emitInRect(7, sy, 16, 1, RGB(r: 255, g: 206, b: 120), 0.28)
        }

        rectDual(27, 18, 14, 16, RGB(r: 58, g: 60, b: 68), RGB(r: 46, g: 30, b: 78), fg: true)
        rectDual(28, 19, 12, 14, RGB(r: 72, g: 74, b: 82), RGB(r: 22, g: 14, b: 52))
        rectDual(28, 30, 12, 1, RGB(r: 92, g: 94, b: 100), cNeonCyan)
        emitInRect(28, 30, 12, 1, cNeonCyan, 0.85)
        let smfPts = [(30,22),(31,22),(30,23),(31,24),(33,22),(33,23),(33,24),(34,23),(35,22),(35,23),(35,24),(37,22),(38,22),(37,23),(37,24)]
        for (px, py) in smfPts {
            pxDual(px, py, RGB(r: 108, g: 110, b: 118), cNeonPink)
            emitIn(px, py, cNeonPink, 0.9)
        }

        rectDual(43, 24, 18, 62, RGB(r: 48, g: 52, b: 60), RGB(r: 64, g: 78, b: 118))
        rectDual(46, 27, 12, 18, RGB(r: 82, g: 86, b: 94), RGB(r: 148, g: 224, b: 255), fg: true)
        rectDual(47, 28, 10, 16, RGB(r: 110, g: 116, b: 126), RGB(r: 178, g: 232, b: 255))
        emitInRect(46, 27, 12, 1, cNeonCyan, 0.55)
        emitInRect(46, 44, 12, 1, cNeonCyan, 0.55)
        rectDual(45, 58, 14, 6, RGB(r: 92, g: 96, b: 104), RGB(r: 228, g: 236, b: 248), fg: true)
        rectDual(48, 64, 8, 22, RGB(r: 68, g: 72, b: 80), RGB(r: 164, g: 182, b: 214), fg: true)
        rectDual(51, 52, 2, 6, RGB(r: 84, g: 88, b: 96), RGB(r: 176, g: 198, b: 228), fg: true)
        rectDual(49, 52, 3, 2, RGB(r: 84, g: 88, b: 96), RGB(r: 176, g: 198, b: 228), fg: true)
        let waterY = 54 + Int(timeSec * 12) % 4
        pxDual(49, waterY, RGB(r: 120, g: 126, b: 134), cNeonCyan)
        emitIn(49, waterY, cNeonCyan, 0.85)
        rectDual(55, 54, 3, 4, RGB(r: 82, g: 86, b: 94), cNeonPink, fg: true)

        rectDual(63, 68, 16, 18, RGB(r: 52, g: 54, b: 62), RGB(r: 86, g: 62, b: 106), fg: true)
        rectDual(65, 59, 7, 9, RGB(r: 78, g: 82, b: 90), RGB(r: 108, g: 118, b: 152), fg: true)
        rectDual(73, 63, 5, 5, RGB(r: 96, g: 98, b: 106), RGB(r: 244, g: 238, b: 232), fg: true)
        for s in 0..<3 {
            let ph = (timeSec * 2.4 + Double(s) * 1.1).truncatingRemainder(dividingBy: 3.4)
            let sx = 75 + Int(round(sin(timeSec * 3.2 + Double(s)) * 2.0))
            let sy = Int(round(60 - ph * 3.4))
            pxDual(sx, sy, RGB(r: 112, g: 114, b: 120), cNeonGold)
            if ph > 0.8 && ph < 2.6 {
                emitIn(sx, sy, cNeonGold, 0.95)
                if s == 0 {
                    emitIn(sx - 1, sy, cNeonPink, 0.65)
                    emitIn(sx + 1, sy, cNeonCyan, 0.65)
                }
            }
        }

        let doorProgress: Double = (currentAct == 0) ? max(0, min(1, (logicX - 40.5) / 4.2)) : (logicX > 170 ? 0 : 1)
        rectDual(82, 34, 15, 52, RGB(r: 48, g: 52, b: 60), RGB(r: 82, g: 60, b: 102), fg: true)
        rectDual(84, 36, 11, 50, RGB(r: 94, g: 98, b: 106), RGB(r: 255, g: 226, b: 154))
        emitInRect(84, 36, 11, 50, RGB(r: 255, g: 212, b: 134), 0.25 + doorProgress * 0.42)
        let doorW = max(3, Int(round(11.0 * (1.0 - doorProgress * 0.75))))
        let doorX = 84 + (11 - doorW)
        rectDual(doorX, 36, doorW, 50, RGB(r: 36, g: 40, b: 48), RGB(r: 64, g: 52, b: 92), fg: true)
        rectDual(doorX + 1, 61, 2, 2, RGB(r: 120, g: 124, b: 130), cNeonGold, fg: true)
        emitInRect(doorX + 1, 61, 2, 2, cNeonGold, 0.7)

        drawSubwayCarriage(startPx: 98, timeSec: timeSec, isEvening: false)

        // 第3幕: 办公室
        rectDual(148, 0, 56, Self.groundY, RGB(r: 36, g: 39, b: 46), RGB(r: 36, g: 48, b: 82))
        rectDual(150, 75, 6, 11, RGB(r: 68, g: 66, b: 64), RGB(r: 156, g: 98, b: 74), fg: true)
        rectDual(149, 64, 8, 11, RGB(r: 72, g: 82, b: 76), RGB(r: 64, g: 184, b: 110), fg: true)
        let dayProg = max(0, min(1, (mins - 570) / 540))
        let skyIn: RGB = dayProg < 0.5
            ? RGB(r: 112, g: 196, b: 255)
            : (dayProg < 0.75 ? RGB(r: 255, g: 138, b: 98) : RGB(r: 52, g: 42, b: 108))
        let skyOutL = UInt8(max(30, Int(round(96 - dayProg * 58))))
        rectDual(157, 12, 38, 26, RGB(r: skyOutL, g: skyOutL + 2, b: skyOutL + 6), skyIn, fg: true)
        let sunX = Int(round(162 + dayProg * 26))
        let sunY = Int(round(24 - sin(dayProg * .pi) * 9))
        rectDual(sunX, sunY, 4, 4, RGB(r: 138, g: 140, b: 148), dayProg > 0.68 ? cNeonPink : cNeonGold)
        emitInRect(sunX, sunY, 4, 4, dayProg > 0.68 ? cNeonPink : cNeonGold, 0.72)
        rectDual(169, 12, 2, 26, RGB(r: 54, g: 58, b: 66), RGB(r: 62, g: 74, b: 118), fg: true)
        rectDual(182, 12, 2, 26, RGB(r: 54, g: 58, b: 66), RGB(r: 62, g: 74, b: 118), fg: true)

        rectDual(158, 68, 43, 18, RGB(r: 52, g: 54, b: 60), RGB(r: 72, g: 84, b: 126), fg: true)
        rectDual(165, 50, 12, 14, RGB(r: 44, g: 46, b: 52), RGB(r: 38, g: 48, b: 86), fg: true)
        rectDual(167, 52, 8, 10, RGB(r: 66, g: 68, b: 74), isLunchNap ? RGB(r: 20, g: 24, b: 46) : RGB(r: 22, g: 38, b: 84))
        if !isLunchNap {
            rectDual(168, 54, 5, 1, RGB(r: 98, g: 100, b: 106), cNeonCyan)
            rectDual(168, 56, 6, 1, RGB(r: 98, g: 100, b: 106), cNeonGold)
            emitInRect(168, 54, 5, 1, cNeonCyan, 0.65)
        }
        rectDual(183, 48, 14, 16, RGB(r: 44, g: 46, b: 52), RGB(r: 38, g: 48, b: 86), fg: true)
        rectDual(185, 50, 10, 12, RGB(r: 66, g: 68, b: 74), RGB(r: 22, g: 32, b: 66))
        fillRect(&inAlbedo, 187, 54, 6, 5, cOrangeCat, 255)
        fillRect(&inAlbedo, 187, 52, 2, 2, cOrangeCat, 255)
        fillRect(&inAlbedo, 191, 52, 2, 2, cOrangeCat, 255)
        emitInRect(187, 54, 6, 5, cOrangeCat, 0.6)
        if sin(timeSec * 2.1) <= 0.88 {
            setPx(&inAlbedo, 188, 56, RGB(r: 30, g: 20, b: 40), 255)
            setPx(&inAlbedo, 191, 56, RGB(r: 30, g: 20, b: 40), 255)
        }
        rectDual(199, 54, 2, 14, RGB(r: 68, g: 70, b: 76), RGB(r: 116, g: 130, b: 178), fg: true)
        rectDual(196, 50, 6, 4, RGB(r: 78, g: 82, b: 88), lampsOn ? cNeonGold : RGB(r: 88, g: 98, b: 134), fg: true)
        if lampsOn {
            emitInRect(196, 50, 6, 4, cNeonGold, 1.0)
            emitInRect(195, 54, 7, 14, cNeonGold, 0.18)
        }

        drawSubwayCarriage(startPx: 204, timeSec: timeSec, isEvening: true)

        let nWallOut = lightsOff ? RGB(r: 16, g: 18, b: 22) : RGB(r: 24, g: 26, b: 32)
        let nWallIn  = lightsOff ? RGB(r: 18, g: 14, b: 52) : RGB(r: 26, g: 22, b: 60)
        rectDual(254, 0, 98, Self.groundY, nWallOut, nWallIn)
        rectDual(254, 34, 8, 52, RGB(r: 42, g: 44, b: 50), RGB(r: 60, g: 50, b: 98), fg: true)
        rectDual(266, 48, 2, 38, RGB(r: 48, g: 50, b: 56), RGB(r: 76, g: 70, b: 122), fg: true)
        rectDual(263, 42, 8, 6, RGB(r: 66, g: 68, b: 74), lightsOff ? RGB(r: 54, g: 48, b: 96) : cNeonGold, fg: true)
        if !lightsOff { emitInRect(263, 42, 8, 6, cNeonGold, 0.85) }

        rectDual(270, 70, 17, 16, RGB(r: 48, g: 50, b: 58), RGB(r: 84, g: 66, b: 140), fg: true)
        rectDual(270, 64, 4, 10, RGB(r: 62, g: 64, b: 72), RGB(r: 110, g: 88, b: 176), fg: true)
        rectDual(293, 68, 16, 18, RGB(r: 44, g: 46, b: 52), RGB(r: 62, g: 54, b: 98), fg: true)
        rectDual(292, 42, 18, 22, RGB(r: 38, g: 40, b: 46), RGB(r: 34, g: 32, b: 72), fg: true)
        rectDual(294, 44, 14, 18, RGB(r: 24, g: 26, b: 32), isGaming ? RGB(r: 14, g: 18, b: 52) : RGB(r: 18, g: 16, b: 38))
        if isGaming {
            let shipY = 52 + Int(round(sin(timeSec * 5.0) * 5.0))
            let boltX = 298 + Int(timeSec * 16) % 9
            rectDual(295, shipY, 3, 2, RGB(r: 112, g: 114, b: 120), cNeonCyan)
            rectDual(boltX, shipY, 2, 1, RGB(r: 126, g: 128, b: 134), cNeonGold)
            rectDual(304, 47, 3, 3, RGB(r: 98, g: 100, b: 106), cNeonPink)
            rectDual(304, 55, 3, 3, RGB(r: 98, g: 100, b: 106), cGreenFull)
            emitInRect(295, shipY, 3, 2, cNeonCyan, 1.0)
            emitInRect(boltX, shipY, 2, 1, cNeonGold, 1.0)
            emitInRect(304, 47, 3, 3, cNeonPink, 0.9)
        }

        rectDual(314, 14, 28, 28, RGB(r: 14, g: 16, b: 20), RGB(r: 16, g: 12, b: 48), fg: true)
        let moonPts = [(329,19),(330,19),(328,20),(327,21),(327,22),(327,23),(328,24),(329,25),(330,25)]
        for (mx, my) in moonPts {
            pxDual(mx, my, RGB(r: 92, g: 94, b: 100), cMoonGold)
            emitIn(mx, my, cMoonGold, 0.95)
        }
        rectDual(314, 60, 4, 26, RGB(r: 54, g: 56, b: 64), RGB(r: 78, g: 62, b: 128), fg: true)
        rectDual(314, 70, 34, 16, RGB(r: 44, g: 46, b: 52), RGB(r: 66, g: 56, b: 124), fg: true)
        rectDual(318, 66, 8, 4, RGB(r: 64, g: 66, b: 74), RGB(r: 166, g: 188, b: 246), fg: true)
        rectDual(325, 68, 22, 10, RGB(r: 52, g: 54, b: 62), RGB(r: 92, g: 118, b: 212), fg: true)

        if lightsOff {
            let z1 = Int(timeSec * 2.4) % 10
            let z2 = Int(timeSec * 2.4 + 5) % 10
            drawPixelZ(330, 56 - z1, cNeonCyan)
            drawPixelZ(337, 48 - z2, cVioletStar)
            let cd = Int(round(sin(timeSec * 0.8) * 4))
            fillRect(&inAlbedo, 308 + cd, 48, 12, 4, cCloudTint, 0)
            fillRect(&inAlbedo, 310 + cd, 46, 8, 2, cWhite, 0)
            emitInRect(310 + cd, 46, 8, 3, cCloudTint, 0.42)
            for i in 0..<2 {
                let ang = timeSec * 2.3 + Double(i) * .pi
                let bx = Int(round(329 + cos(ang) * 9.5))
                let by = Int(round(22 + sin(ang) * 6.8))
                let flap = sin(timeSec * 14 + Double(i)) > 0 ? 1 : 0
                setPx(&inAlbedo, bx, by, cButterCyan, 255)
                fillRect(&inAlbedo, bx - 2, by - flap, 2, 2, cVioletStar, 255)
                fillRect(&inAlbedo, bx + 1, by - flap, 2, 2, cVioletStar, 255)
                emitIn(bx, by, cButterCyan, 1.0)
                emitInRect(bx - 2, by - flap, 2, 2, cVioletStar, 0.85)
                emitInRect(bx + 1, by - flap, 2, 2, cVioletStar, 0.85)
            }
        }

        for (sx, sw) in [(0, 98), (148, 56), (254, 98)] {
            rectDual(sx, Self.groundY, sw, 2, RGB(r: 94, g: 98, b: 108), RGB(r: 124, g: 152, b: 236))
            rectDual(sx, Self.groundY + 2, sw, Self.PH - Self.groundY - 2, RGB(r: 62, g: 65, b: 72), RGB(r: 58, g: 66, b: 114))
        }
        rectDual(98, Self.groundY, 50, 2, RGB(r: 94, g: 98, b: 108), RGB(r: 124, g: 152, b: 236))
        rectDual(204, Self.groundY, 50, 2, RGB(r: 94, g: 98, b: 108), RGB(r: 124, g: 152, b: 236))

        for nx in DaySchedule.nodes {
            let px = Int(nx) * 2
            rectDual(px - 1, Self.groundY, 2, 2, RGB(r: 120, g: 124, b: 132), cNeonCyan)
            emitInRect(px - 1, Self.groundY, 2, 2, cNeonCyan, 0.6)
        }

        drawProtagonist(logicX: logicX, timeSec: timeSec, isMoving: isMoving, walkPhase: walkPhase, act: currentAct, mins: mins)
    }

    private func drawSubwayCarriage(startPx: Int, timeSec: Double, isEvening: Bool) {
        let lineCol = isEvening ? cVioletStar : cNeonCyan
        let wallOut = isEvening ? RGB(r: 26, g: 28, b: 34) : RGB(r: 30, g: 33, b: 40)
        let wallIn  = isEvening ? RGB(r: 34, g: 22, b: 70) : RGB(r: 26, g: 36, b: 70)
        let seatOut = isEvening ? RGB(r: 44, g: 46, b: 54) : RGB(r: 46, g: 50, b: 58)
        let seatIn  = isEvening ? RGB(r: 62, g: 48, b: 122) : RGB(r: 48, g: 86, b: 162)
        let shake = Int(round(sin(timeSec * 16.0) * 0.4))

        rectDual(startPx, 0, 50, Self.groundY, wallOut, wallIn)
        rectDual(startPx + 2, 4 + shake, 46, 8, RGB(r: 56, g: 60, b: 70), RGB(r: 64, g: 78, b: 128), fg: true)
        rectDual(startPx, 10 + shake, 50, 2, RGB(r: 82, g: 86, b: 96), lineCol)
        emitInRect(startPx, 10 + shake, 50, 2, lineCol, 0.45)
        rectDual(startPx, 68 + shake, 50, 2, RGB(r: 78, g: 82, b: 92), lineCol)

        for doorX in [startPx + 1, startPx + 41] {
            rectDual(doorX, 15 + shake, 8, 71, RGB(r: 48, g: 52, b: 60), RGB(r: 60, g: 72, b: 118), fg: true)
            rectDual(doorX + 4, 16 + shake, 1, 69, RGB(r: 22, g: 24, b: 30), RGB(r: 26, g: 30, b: 56), fg: true)
            rectDual(doorX + 1, 22 + shake, 2, 28, RGB(r: 18, g: 20, b: 26), RGB(r: 16, g: 20, b: 48))
            rectDual(doorX + 5, 22 + shake, 2, 28, RGB(r: 18, g: 20, b: 26), RGB(r: 16, g: 20, b: 48))
            rectDual(doorX, 84, 8, 2, RGB(r: 110, g: 108, b: 92), cNeonGold)
        }

        rectDual(startPx + 10, 18 + shake, 30, 2, RGB(r: 102, g: 106, b: 118), RGB(r: 176, g: 212, b: 255), fg: true)
        for i in 0..<4 {
            let rx = startPx + 14 + i * 7 + Int(round(sin(timeSec * 3.8 + Double(i)) * 0.7))
            rectDual(rx, 20 + shake, 1, 4, RGB(r: 82, g: 86, b: 94), RGB(r: 148, g: 186, b: 242), fg: true)
            rectDual(rx - 2, 25 + shake, 5, 3, RGB(r: 66, g: 70, b: 78), lineCol, fg: true)
            pxDual(rx, 26 + shake, wallOut, wallIn)
        }
        rectDual(startPx + 12, 18 + shake, 2, 68, RGB(r: 104, g: 108, b: 118), RGB(r: 182, g: 214, b: 255), fg: true)
        rectDual(startPx + 37, 18 + shake, 2, 68, RGB(r: 104, g: 108, b: 118), RGB(r: 182, g: 214, b: 255), fg: true)

        rectDual(startPx + 13, 74 + shake, 24, 12, seatOut, seatIn, fg: true)
        for wi in 0..<2 {
            let wx0 = startPx + (wi == 0 ? 13 : 26)
            rectDual(wx0, 29 + shake, 11, 27, RGB(r: 16, g: 18, b: 24), isEvening ? RGB(r: 24, g: 14, b: 62) : RGB(r: 14, g: 20, b: 44), fg: true)
            if !isEvening {
                let pX = wx0 + Int(timeSec * 42 + Double(wi * 6)) % 11
                rectDual(pX, 29 + shake, 2, 27, RGB(r: 30, g: 34, b: 42), RGB(r: 28, g: 38, b: 72))
                for k in 0..<3 {
                    let lx = wx0 + Int(timeSec * 56 + Double(k * 4 + wi * 3)) % 11
                    let ly = 34 + k * 7 + shake
                    for dx in 0..<4 {
                        let px = wx0 + (lx - wx0 + dx) % 11
                        let col = k % 2 == 0 ? cNeonGold : cNeonCyan
                        pxDual(px, ly, RGB(r: 78, g: 82, b: 90), col)
                        emitIn(px, ly, col, 0.9)
                    }
                }
            } else {
                for bx in 0..<11 {
                    let colId = Int(timeSec * 8.0) + bx + wi * 15
                    let bH = 6 + ((colId * 11) % 9)
                    let topY = 56 - bH + shake
                    rectDual(wx0 + bx, topY, 1, bH, RGB(r: 28, g: 30, b: 36), RGB(r: 42, g: 24, b: 88))
                    for wy in stride(from: topY + 2, to: 54 + shake, by: 3) where (colId + wy) % 3 == 0 {
                        let winCol = ((colId + wy) % 6 == 0) ? cNeonCyan : cNeonGold
                        pxDual(wx0 + bx, wy, RGB(r: 86, g: 88, b: 94), winCol)
                        emitIn(wx0 + bx, wy, winCol, 0.85)
                    }
                }
            }
        }
        rectDual(startPx + 6, Self.groundY + 4, 8, 4, RGB(r: 26, g: 28, b: 34), RGB(r: 24, g: 28, b: 52))
        rectDual(startPx + 36, Self.groundY + 4, 8, 4, RGB(r: 26, g: 28, b: 34), RGB(r: 24, g: 28, b: 52))
        rectDual(startPx, Self.groundY + 8, 50, 2, RGB(r: 74, g: 78, b: 86), RGB(r: 98, g: 118, b: 178))
    }

    private func drawMaleHead(_ hx: Int, _ hy: Int, _ timeSec: Double, closedEyes: Bool = false, headTiltX: Int = 0, headphones: Bool = false) {
        let x = hx + headTiltX
        let y = hy
        rectDual(x + 2, y, 6, 2, cHairOut, cHairBase, fg: true)
        rectDual(x + 3, y, 4, 1, RGB(r: 196, g: 198, b: 204), cHairHi, fg: true)
        rectDual(x + 1, y + 1, 8, 3, cHairOut, cHairBase, fg: true)
        rectDual(x + 1, y + 3, 2, 3, RGB(r: 120, g: 122, b: 130), cHairSh, fg: true)
        rectDual(x + 2, y + 4, 7, 5, cSkinOut, cSkinBase, fg: true)
        rectDual(x + 3, y + 8, 5, 1, RGB(r: 164, g: 166, b: 172), cSkinSh, fg: true)
        pxDual(x + 4, y + 4, RGB(r: 110, g: 112, b: 118), cHairSh, fg: true)
        pxDual(x + 7, y + 4, RGB(r: 110, g: 112, b: 118), cHairSh, fg: true)
        if closedEyes || sin(timeSec * 1.65) > 0.965 {
            rectDual(x + 4, y + 6, 2, 1, RGB(r: 66, g: 68, b: 74), cEyeDark, fg: true)
            rectDual(x + 7, y + 6, 2, 1, RGB(r: 66, g: 68, b: 74), cEyeDark, fg: true)
        } else {
            rectDual(x + 4, y + 5, 1, 2, RGB(r: 46, g: 48, b: 54), cEyeDark, fg: true)
            rectDual(x + 7, y + 5, 1, 2, RGB(r: 46, g: 48, b: 54), cEyeDark, fg: true)
            pxDual(x + 4, y + 5, RGB(r: 196, g: 198, b: 204), cWhite, fg: true)
            pxDual(x + 7, y + 5, RGB(r: 196, g: 198, b: 204), cWhite, fg: true)
        }
        if headphones {
            rectDual(x + 2, y - 1, 5, 1, RGB(r: 150, g: 154, b: 162), cNeonCyan, fg: true)
            rectDual(x + 1, y + 4, 2, 4, RGB(r: 130, g: 134, b: 142), RGB(r: 44, g: 164, b: 208), fg: true)
            rectDual(x + 1, y + 5, 1, 2, RGB(r: 190, g: 194, b: 202), cNeonCyan, fg: true)
            emitInRect(x + 1, y + 5, 1, 2, cNeonCyan, 0.9)
        }
    }

    private func drawPixelZ(_ zx: Int, _ zy: Int, _ c: RGB) {
        rectDual(zx, zy, 3, 1, RGB(r: 110, g: 114, b: 122), c, fg: true)
        pxDual(zx + 2, zy + 1, RGB(r: 110, g: 114, b: 122), c, fg: true)
        pxDual(zx + 1, zy + 2, RGB(r: 110, g: 114, b: 122), c, fg: true)
        rectDual(zx, zy + 3, 3, 1, RGB(r: 110, g: 114, b: 122), c, fg: true)
        emitInRect(zx, zy, 3, 1, c, 0.75)
        emitInRect(zx, zy + 3, 3, 1, c, 0.75)
    }

    private func drawProtagonist(logicX: Double, timeSec: Double, isMoving: Bool, walkPhase: Double, act: Int, mins: Double) {
        let wx = DaySchedule.wrapX(logicX)
        let (node, dist) = DaySchedule.nearestNode(at: wx)
        let dissolveRadius = 2.6
        let isDissolving = dist < dissolveRadius

        var outA = outfitIndex(for: act)
        var outB = outA
        var mixT = 0.0
        var actA = act
        var actB = act
        if isDissolving {
            actA = node == 49 ? 0 : node == 74 ? 1 : node == 102 ? 2 : 3
            actB = actA + 1
            outA = outfitIndex(for: actA)
            outB = outfitIndex(for: actB)
            let signed = DaySchedule.periodicDelta(from: Double(node), to: wx)
            mixT = (signed + dissolveRadius) / (dissolveRadius * 2)
        }

        let isWashUp = !isDissolving && act == 0 && wx >= 18.5 && wx <= 27.5
        let isDoorOpen = !isDissolving && act == 0 && wx >= 40.0 && wx <= 46.2
        let isOfficeDesk = !isDissolving && act == 2 && wx >= 77.5 && wx <= 97.5
        let isNoonNap = isOfficeDesk && mins >= 705 && mins <= 765
        let isGaming = !isDissolving && act == 4 && wx >= 134 && wx <= 146 && mins < 1295
        let isBedSleep = !isDissolving && act == 4 && mins >= 1365

        func pickOutfit(_ px: Int, _ py: Int) -> Outfit {
            if !isDissolving { return Self.outfits[outA] }
            let b = (Double(Self.bayer4[((py % 4) + 4) % 4][((px % 4) + 4) % 4]) + 0.5) / 16.0
            return mixT > b ? Self.outfits[outB] : Self.outfits[outA]
        }

        let ix = Int(round(logicX * 2.0))
        let badgeX = ix - 4
        var badgeY = Self.groundY - 34

        if isBedSleep {
            let breathe = Int(round(sin(timeSec * 1.9) * 0.6))
            let sx = ix - 11
            let sy = Self.groundY - 17 + breathe
            rectDual(sx, sy + 4, 8, 5, RGB(r: 130, g: 134, b: 142), RGB(r: 202, g: 218, b: 255), fg: true)
            rectDual(sx + 2, sy + 1, 6, 4, cHairOut, cHairBase, fg: true)
            rectDual(sx + 5, sy + 3, 5, 4, cSkinOut, cSkinBase, fg: true)
            rectDual(sx + 6, sy + 5, 2, 1, RGB(r: 66, g: 68, b: 74), cEyeDark, fg: true)
            rectDual(sx + 8, sy + 2, 14, 7, RGB(r: 104, g: 108, b: 118), RGB(r: 94, g: 142, b: 232), fg: true)
            badgeY = Self.groundY - 26
        } else if isOfficeDesk {
            let of = Self.outfits[2]
            let cx = ix - 6
            pxDual(cx + 1, Self.groundY - 1, RGB(r: 54, g: 56, b: 62), RGB(r: 86, g: 98, b: 138), fg: true)
            pxDual(cx + 5, Self.groundY - 1, RGB(r: 54, g: 56, b: 62), RGB(r: 86, g: 98, b: 138), fg: true)
            rectDual(cx + 4, Self.groundY - 7, 2, 5, RGB(r: 58, g: 60, b: 68), RGB(r: 78, g: 92, b: 136), fg: true)
            rectDual(cx + 1, Self.groundY - 9, 9, 2, RGB(r: 74, g: 78, b: 86), RGB(r: 96, g: 124, b: 192), fg: true)
            if isNoonNap {
                rectDual(cx - 3, Self.groundY - 21, 3, 12, RGB(r: 64, g: 68, b: 76), RGB(r: 84, g: 110, b: 178), fg: true)
                let br = sin(timeSec * 1.8) > 0.45 ? 1 : 0
                let by = Self.groundY - 26 + br
                drawMaleHead(cx - 1, by, timeSec, closedEyes: true, headTiltX: -1)
                rectDual(cx + 1, by + 9, 7, 8, RGB(r: 186, g: 188, b: 194), of.top, fg: true)
                rectDual(cx + 4, by + 9, 2, 5, RGB(r: 90, g: 94, b: 102), of.accent, fg: true)
                rectDual(cx + 3, Self.groundY - 10, 8, 3, toGray(of.pants), of.pants, fg: true)
                rectDual(cx + 9, Self.groundY - 7, 3, 5, toGray(of.pants), of.pants, fg: true)
                let z1 = Int(timeSec * 2.2) % 6
                drawPixelZ(cx + 9, by - 4 - z1, cNeonCyan)
                badgeY = by - 9
            } else {
                rectDual(cx, Self.groundY - 21, 2, 12, RGB(r: 64, g: 68, b: 76), RGB(r: 84, g: 110, b: 178), fg: true)
                let by = Self.groundY - 27
                drawMaleHead(cx + 1, by, timeSec)
                rectDual(cx + 2, by + 9, 7, 9, RGB(r: 186, g: 188, b: 194), of.top, fg: true)
                rectDual(cx + 5, by + 9, 2, 6, RGB(r: 90, g: 94, b: 102), of.accent, fg: true)
                let tL = sin(timeSec * 18) > 0 ? 0 : 1
                rectDual(cx + 7, by + 11 + tL, 4, 2, RGB(r: 164, g: 166, b: 172), shade(of.top, 0.9), fg: true)
                pxDual(cx + 11, by + 12 + tL, cSkinOut, cSkinBase, fg: true)
                rectDual(cx + 3, Self.groundY - 10, 8, 3, toGray(of.pants), of.pants, fg: true)
                rectDual(cx + 9, Self.groundY - 7, 3, 5, toGray(of.pants), of.pants, fg: true)
                badgeY = by - 9
            }
        } else if isGaming {
            let of = Self.outfits[0]
            let bob = sin(timeSec * 5.8) > 0.65 ? -1 : 0
            let gx = ix - 6
            let gy = Self.groundY - 25 + bob
            drawMaleHead(gx + 1, gy, timeSec)
            rectDual(gx + 2, gy + 9, 7, 8, toGray(of.top), of.top, fg: true)
            rectDual(gx + 3, Self.groundY - 9, 8, 3, toGray(of.pants), of.pants, fg: true)
            rectDual(gx + 9, Self.groundY - 6, 3, 4, toGray(of.pants), of.pants, fg: true)
            let mash = sin(timeSec * 16) > 0 ? 0 : 1
            rectDual(gx + 11, gy + 11 + mash, 4, 3, RGB(r: 80, g: 84, b: 94), RGB(r: 52, g: 58, b: 96), fg: true)
            emitIn(gx + 12, gy + 12 + mash, cNeonPink, 0.9)
            emitIn(gx + 14, gy + 12 + mash, cNeonCyan, 0.9)
            badgeY = gy - 9
        } else {
            let walkSin = sin(walkPhase)
            let stride = isDissolving ? walkSin : (isMoving ? walkSin : 0)
            let legSep = Int(round(stride * 3.2))
            let bob = isMoving ? (abs(cos(walkPhase)) > 0.65 ? -1 : 0) : (sin(timeSec * 2.2) > 0.5 ? 1 : 0)
            let bx = ix - 5
            let by = Self.groundY - 24 + bob
            let showHP = act == 1 || (isDissolving && (actA == 1 || actB == 1) && (actB == 1 ? mixT > 0.45 : mixT < 0.55))

            drawMaleHead(bx, by, timeSec, headphones: showHP)

            for dy in 0..<7 {
                for dx in 2...8 {
                    let of = pickOutfit(bx + dx, by + 9 + dy)
                    var col = of.top
                    if dy <= 1 && (dx == 4 || dx == 5) { col = of.accent }
                    else if of.hasTie && dx == 5 && dy >= 2 && dy <= 5 { col = of.accent }
                    pxDual(bx + dx, by + 9 + dy, toGray(col), col, fg: true)
                }
            }

            let lx = bx + 3 - legSep
            let rx = bx + 6 + legSep
            let ofL = pickOutfit(lx, by + 17)
            let ofR = pickOutfit(rx, by + 17)
            rectDual(bx + 3, by + 16, 5, 2, toGray(ofL.pants), ofL.pants, fg: true)
            rectDual(lx, by + 18, 2, 4, toGray(ofL.pants, 0.9), shade(ofL.pants, 0.88), fg: true)
            rectDual(lx, by + 22, 3, 2, toGray(ofL.shoes), shade(ofL.shoes, 0.88), fg: true)
            rectDual(rx, by + 18, 2, 4, toGray(ofR.pants), ofR.pants, fg: true)
            rectDual(rx, by + 22, 3, 2, toGray(ofR.shoes), ofR.shoes, fg: true)

            let ofF = pickOutfit(bx + 7, by + 11)
            if isWashUp {
                let bm = Int(round(sin(timeSec * 14) * 1.2))
                rectDual(bx + 7, by + 10, 2, 3, toGray(ofF.top), ofF.top, fg: true)
                rectDual(bx + 8, by + 7 + bm, 2, 3, cSkinOut, cSkinBase, fg: true)
                rectDual(bx + 7, by + 6 + bm, 4, 1, RGB(r: 160, g: 164, b: 172), cNeonCyan, fg: true)
                let bub = Int(timeSec * 4) % 3
                pxDual(bx + 8, by + 7 - bub, RGB(r: 210, g: 220, b: 235), cWhite, fg: true)
                emitIn(bx + 8, by + 7 - bub, cNeonCyan, 0.7)
            } else if isDoorOpen {
                rectDual(bx + 7, by + 10, 5, 2, toGray(ofF.top), ofF.top, fg: true)
                rectDual(bx + 12, by + 10, 2, 2, cSkinOut, cSkinBase, fg: true)
            } else {
                let armOff = Int(round(stride * 2.2))
                rectDual(bx + 7 + max(0, armOff), by + 10, 2, 6, toGray(ofF.top), ofF.top, fg: true)
                pxDual(bx + 7 + max(0, armOff), by + 16, cSkinOut, cSkinBase, fg: true)
            }
            badgeY = by - 9
        }

        // 头顶镜内专属彩蛋 (简洁精致)
        if !isDissolving && badgeY > 4 {
            if act == 0 {
                if isWashUp {
                    let sp = Int(timeSec * 4) % 2
                    pxDual(badgeX + 2, badgeY + 1 - sp, RGB(r: 190, g: 210, b: 230), cNeonCyan, fg: true)
                    pxDual(badgeX + 6, badgeY + 2 + sp, RGB(r: 190, g: 210, b: 230), cWhite, fg: true)
                    emitIn(badgeX + 2, badgeY + 1 - sp, cNeonCyan, 0.9)
                } else if sin(timeSec * 6.5) > -0.15 {
                    fillRect(&inAlbedo, badgeX, badgeY, 9, 5, RGB(r: 56, g: 20, b: 34), 255)
                    fillRect(&inAlbedo, badgeX + 9, badgeY + 1, 1, 3, RGB(r: 220, g: 120, b: 140), 255)
                    fillRect(&inAlbedo, badgeX + 1, badgeY + 1, 2, 3, cRedAlert, 255)
                    emitInRect(badgeX + 1, badgeY + 1, 2, 3, cRedAlert, 1.0)
                }
            } else if act == 1 {
                let n1 = Int(timeSec * 3.8) % 6
                fillRect(&inAlbedo, badgeX + 7, badgeY + 3 - n1, 2, 2, cNeonCyan, 255)
                fillRect(&inAlbedo, badgeX + 8, badgeY - n1, 1, 3, cNeonCyan, 255)
                emitInRect(badgeX + 7, badgeY + 3 - n1, 2, 2, cNeonCyan, 0.95)
            } else if act == 2 {
                if isNoonNap {
                    fillRect(&inAlbedo, badgeX, badgeY, 9, 5, RGB(r: 24, g: 58, b: 44), 255)
                    fillRect(&inAlbedo, badgeX + 9, badgeY + 1, 1, 3, RGB(r: 140, g: 255, b: 190), 255)
                    let bars = (Int(timeSec * 2.4) % 3) + 1
                    fillRect(&inAlbedo, badgeX + 1, badgeY + 1, bars * 2 + 1, 3, cGreenFull, 255)
                    emitInRect(badgeX + 1, badgeY + 1, bars * 2 + 1, 3, cGreenFull, 0.9)
                } else if mins >= 1020 {
                    fillRect(&inAlbedo, badgeX, badgeY, 9, 5, RGB(r: 68, g: 20, b: 34), 255)
                    fillRect(&inAlbedo, badgeX + 9, badgeY + 1, 1, 3, RGB(r: 255, g: 110, b: 120), 255)
                    if sin(timeSec * 8.0) > -0.1 {
                        fillRect(&inAlbedo, badgeX + 1, badgeY + 1, 3, 3, cRedAlert, 255)
                        emitInRect(badgeX + 1, badgeY + 1, 3, 3, cRedAlert, 1.0)
                    }
                } else {
                    fillRect(&inAlbedo, badgeX, badgeY, 9, 5, RGB(r: 32, g: 46, b: 72), 255)
                    fillRect(&inAlbedo, badgeX + 9, badgeY + 1, 1, 3, RGB(r: 160, g: 190, b: 230), 255)
                    fillRect(&inAlbedo, badgeX + 1, badgeY + 1, 5, 3, cNeonGold, 255)
                    emitInRect(badgeX + 1, badgeY + 1, 5, 3, cNeonGold, 0.8)
                }
            } else if act == 3 {
                let hx = badgeX + 1
                let hy = badgeY - 1
                setPx(&inAlbedo, hx + 3, hy, RGB(r: 255, g: 140, b: 110), 255)
                fillRect(&inAlbedo, hx + 2, hy + 1, 3, 1, RGB(r: 255, g: 152, b: 120), 255)
                fillRect(&inAlbedo, hx + 1, hy + 2, 5, 1, RGB(r: 255, g: 168, b: 130), 255)
                fillRect(&inAlbedo, hx + 1, hy + 3, 5, 3, RGB(r: 255, g: 230, b: 184), 255)
                fillRect(&inAlbedo, hx + 3, hy + 4, 2, 2, cNeonGold, 255)
                emitInRect(hx + 3, hy + 4, 2, 2, cNeonGold, 1.0)
            } else if act == 4 {
                if isGaming {
                    let sp = Int(timeSec * 5) % 2
                    fillRect(&inAlbedo, badgeX + 1, badgeY + 2 - sp, 2, 2, cNeonPink, 255)
                    fillRect(&inAlbedo, badgeX + 5, badgeY + 1 + sp, 2, 2, cNeonCyan, 255)
                    emitInRect(badgeX + 1, badgeY + 2 - sp, 2, 2, cNeonPink, 0.95)
                    emitInRect(badgeX + 5, badgeY + 1 + sp, 2, 2, cNeonCyan, 0.95)
                } else {
                    fillRect(&inAlbedo, badgeX, badgeY, 9, 5, RGB(r: 24, g: 62, b: 46), 255)
                    fillRect(&inAlbedo, badgeX + 9, badgeY + 1, 1, 3, RGB(r: 140, g: 255, b: 185), 255)
                    fillRect(&inAlbedo, badgeX + 1, badgeY + 1, 7, 3, cGreenFull, 255)
                    emitInRect(badgeX + 1, badgeY + 1, 7, 3, cGreenFull, 0.95)
                }
            }
        }
    }

    // 320x64 全景展开切片：完整呈现人物全身、家具与地面，并减弱边缘玻璃光晕
    public func makeExpandedIslandCGImage(logicX: Double, timeSec: Double) -> CGImage? {
        render(logicX: logicX, timeSec: timeSec, isMoving: false, walkPhase: 0)
        let outW = 320
        let outH = 64
        var rgba = [UInt8](repeating: 0, count: outW * outH * 4)

        let centerPxX = logicX * 2.0
        let centerPxY = 53.0
        let lensRadiusPx = 30.0

        for py in 0..<outH {
            // 完整映射 y = 4..96 (不裁剪脚底和头顶)
            let worldY = 4.0 + (Double(py) / Double(outH)) * 92.0
            for px in 0..<outW {
                let relX = Double(px) - Double(outW) * 0.5
                let worldX = centerPxX + relX * 0.95
                let dy = worldY - centerPxY
                let dx = worldX - centerPxX
                let dist = hypot(dx, dy)
                let r = dist / lensRadiusPx

                let dstIdx = (py * outW + px) * 4
                if r <= 1.0 {
                    let mag = 1.15
                    let sx = centerPxX + dx / mag
                    let sy = centerPxY + dy / mag
                    var ix = Int(sx.rounded()) % Self.PW
                    if ix < 0 { ix += Self.PW }
                    let iy = max(0, min(Self.PH - 1, Int(sy.rounded())))
                    let srcIdx = (iy * Self.PW + ix) * 4

                    var cr = Double(inAlbedo[srcIdx]) + Double(inEmit[srcIdx]) * 0.85
                    var cg = Double(inAlbedo[srcIdx + 1]) + Double(inEmit[srcIdx + 1]) * 0.85
                    var cb = Double(inAlbedo[srcIdx + 2]) + Double(inEmit[srcIdx + 2]) * 0.85
                    // 极克制的薄晶玻璃边缘，不糊也不刺眼
                    if r > 0.84 {
                        let rim = pow((r - 0.84) / 0.16, 2.2)
                        cr += rim * 36; cg += rim * 46; cb += rim * 76
                    }
                    rgba[dstIdx]     = UInt8(min(255, max(0, Int(cr))))
                    rgba[dstIdx + 1] = UInt8(min(255, max(0, Int(cg))))
                    rgba[dstIdx + 2] = UInt8(min(255, max(0, Int(cb))))
                    rgba[dstIdx + 3] = 255
                } else {
                    var ix = Int(worldX.rounded()) % Self.PW
                    if ix < 0 { ix += Self.PW }
                    let iy = max(0, min(Self.PH - 1, Int(worldY.rounded())))
                    let srcIdx = (iy * Self.PW + ix) * 4
                    let lum = (Double(outAlbedo[srcIdx]) * 0.3 + Double(outAlbedo[srcIdx + 1]) * 0.59 + Double(outAlbedo[srcIdx + 2]) * 0.11)
                    let bay = Double(Self.bayer4[py % 4][px % 4] - 8) * 1.4
                    let g = UInt8(min(255, max(0, Int(lum + bay))))
                    rgba[dstIdx]     = g
                    rgba[dstIdx + 1] = g
                    rgba[dstIdx + 2] = UInt8(min(255, Int(g) + 4))
                    rgba[dstIdx + 3] = 255
                }
            }
        }
        return Self.cgImageFromRGBA(rgba, width: outW, height: outH)
    }

    public func makeCompactAvatarCGImage(logicX: Double, timeSec: Double) -> CGImage? {
        render(logicX: logicX, timeSec: timeSec, isMoving: false, walkPhase: 0)
        let size = 24
        var rgba = [UInt8](repeating: 0, count: size * size * 4)
        let cx = Int(round(logicX * 2.0)) - size / 2
        let cy = Self.groundY - 26
        for py in 0..<size {
            let iy = max(0, min(Self.PH - 1, cy + py))
            for px in 0..<size {
                var ix = (cx + px) % Self.PW
                if ix < 0 { ix += Self.PW }
                let sIdx = (iy * Self.PW + ix) * 4
                let dIdx = (py * size + px) * 4
                rgba[dIdx]     = UInt8(min(255, Int(inAlbedo[sIdx])     + Int(inEmit[sIdx])))
                rgba[dIdx + 1] = UInt8(min(255, Int(inAlbedo[sIdx + 1]) + Int(inEmit[sIdx + 1])))
                rgba[dIdx + 2] = UInt8(min(255, Int(inAlbedo[sIdx + 2]) + Int(inEmit[sIdx + 2])))
                rgba[dIdx + 3] = 255
            }
        }
        return Self.cgImageFromRGBA(rgba, width: size, height: size)
    }

    private static func cgImageFromRGBA(_ bytes: [UInt8], width: Int, height: Int) -> CGImage? {
        let data = Data(bytes)
        guard let provider = CGDataProvider(data: data as CFData) else { return nil }
        return CGImage(
            width: width,
            height: height,
            bitsPerComponent: 8,
            bitsPerPixel: 32,
            bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
            provider: provider,
            decode: nil,
            shouldInterpolate: false,
            intent: .defaultIntent
        )
    }
}