# 像素灵动岛（PixelDayIsland）iOS 工程完整源码手册

本工程支持 **无 Mac 环境开发**：在 Windows 上使用 VS Code 编码，通过 **GitHub Actions** 免费云端 macOS 自动生成 `.ipa`，再使用 **Sideloadly / SideStore** 侧载到支持灵动岛的 iPhone（iPhone 14 Pro 及以上，iOS 17.0+）。

---

## 一、工程目录结构

```text
PixelDayIsland/
├── project.yml
├── .github/
│   └── workflows/
│       └── build.yml
├── Shared/
│   ├── DaySchedule.swift
│   ├── DayIslandAttributes.swift
│   ├── DayIslandIntents.swift
│   └── PixelSceneRenderer.swift
├── App/
│   ├── Info.plist
│   ├── PixelDayIslandApp.swift
│   ├── ContentView.swift
│   ├── PixelIslandMetalView.swift
│   └── Shaders.metal
└── Widget/
    ├── Info.plist
    └── DayIslandLiveActivity.swift
```

---

## 二、一键自动生成全部文件（Windows VS Code 终端）

将本文档保存为 `PixelDayIsland.md` 放到空文件夹 `PixelDayIsland` 中，在 VS Code 打开终端（PowerShell）运行以下脚本，即可自动创建全部目录与 13 个源码文件（UTF-8 无 BOM）：

```powershell
$md = Get-Content -Raw -Encoding UTF8 "PixelDayIsland.md"
$pattern = '(?ms)^### 📄 `([^`]+)`\r?\n```[^\r\n]*\r?\n(.*?)\r?\n```'
[regex]::Matches($md, $pattern) | ForEach-Object {
  $path = $_.Groups[1].Value
  $code = $_.Groups[2].Value
  $dir = Split-Path $path
  if ($dir -and !(Test-Path $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
  [System.IO.File]::WriteAllText((Join-Path (Get-Location) $path), $code, [System.Text.UTF8Encoding]::new($false))
  Write-Host "Created $path"
}
```

---

## 三、工程全部源码文件

### 📄 `project.yml`
```yaml
name: PixelDayIsland
options:
  bundleIdPrefix: com.pixelisland
  deploymentTarget:
    iOS: "17.0"
  xcodeVersion: "15.4"

settings:
  base:
    SWIFT_VERSION: "5.9"
    TARGETED_DEVICE_FAMILY: "1"

targets:
  PixelDayIsland:
    type: application
    platform: iOS
    sources:
      - path: App
      - path: Shared
    info:
      path: App/Info.plist
    settings:
      base:
        PRODUCT_BUNDLE_IDENTIFIER: com.pixelisland.dayapp
        MARKETING_VERSION: "1.0.0"
        CURRENT_PROJECT_VERSION: "1"
    dependencies:
      - target: PixelDayIslandWidget
        embed: true

  PixelDayIslandWidget:
    type: app-extension
    platform: iOS
    sources:
      - path: Widget
      - path: Shared
    info:
      path: Widget/Info.plist
    settings:
      base:
        PRODUCT_BUNDLE_IDENTIFIER: com.pixelisland.dayapp.widget
        MARKETING_VERSION: "1.0.0"
        CURRENT_PROJECT_VERSION: "1"
        SKIP_INSTALL: YES
        LD_RUNPATH_SEARCH_PATHS:
          - "$(inherited)"
          - "@executable_path/Frameworks"
          - "@executable_path/../../Frameworks"
```

### 📄 `.github/workflows/build.yml`
```yaml
name: Build Unsigned IPA

on:
  push:
    branches: [ "main", "master" ]
  workflow_dispatch:

jobs:
  build-ipa:
    runs-on: macos-15
    steps:
      - name: Checkout repository
        uses: actions/checkout@v4

      - name: Install XcodeGen
        run: brew install xcodegen

      - name: Generate Xcode Project
        run: xcodegen generate

      - name: Build iOS App & Widget Extension
        run: |
          xcodebuild \
            -project PixelDayIsland.xcodeproj \
            -scheme PixelDayIsland \
            -configuration Release \
            -sdk iphoneos \
            -derivedDataPath build \
            CODE_SIGNING_ALLOWED=NO \
            CODE_SIGNING_REQUIRED=NO \
            CODE_SIGN_IDENTITY="" \
            clean build

      - name: Package Unsigned IPA
        run: |
          mkdir -p Payload
          cp -r build/Build/Products/Release-iphoneos/PixelDayIsland.app Payload/
          zip -qry PixelDayIsland-unsigned.ipa Payload

      - name: Upload IPA Artifact
        uses: actions/upload-artifact@v4
        with:
          name: PixelDayIsland-unsigned-ipa
          path: PixelDayIsland-unsigned.ipa
```

### 📄 `Shared/DaySchedule.swift`
```swift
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
```

### 📄 `Shared/DayIslandAttributes.swift`
```swift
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
```

### 📄 `Shared/DayIslandIntents.swift`
```swift
import ActivityKit
import AppIntents
import Foundation

public struct ShiftSceneIntent: LiveActivityIntent {
    public static var title: LocalizedStringResource = "切换作息场景"

    @Parameter(title: "Delta")
    public var delta: Int

    public init() {
        self.delta = 1
    }

    public init(delta: Int) {
        self.delta = delta
    }

    public func perform() async throws -> some IntentResult {
        let stops = DaySchedule.stops
        for activity in Activity<DayIslandAttributes>.activities {
            let curX = activity.content.state.logicX
            let curIdx = DaySchedule.nearestStopIndex(at: curX)
            let nextIdx = (curIdx + delta + stops.count) % stops.count
            let nextState = DayIslandAttributes.ContentState(
                logicX: stops[nextIdx].logicX,
                isLiveMode: false,
                updatedAt: Date()
            )
            await activity.update(ActivityContent(state: nextState, staleDate: nil))
        }
        return .result()
    }
}

public struct SyncLiveTimeIntent: LiveActivityIntent {
    public static var title: LocalizedStringResource = "同步真实时间"

    public init() {}

    public func perform() async throws -> some IntentResult {
        let nowX = DaySchedule.logicX(for: Date())
        let nextState = DayIslandAttributes.ContentState(
            logicX: nowX,
            isLiveMode: true,
            updatedAt: Date()
        )
        for activity in Activity<DayIslandAttributes>.activities {
            await activity.update(ActivityContent(state: nextState, staleDate: nil))
        }
        return .result()
    }
}
```

### 📄 `Shared/PixelSceneRenderer.swift`
```swift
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

    private func toGray(_ c: RGB, scale: Double = 1.0) -> RGB {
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
            if ph > 0.8 && ph < 2.6 { emitIn(sx, sy, cNeonGold, 0.95) }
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

        if isBedSleep {
            let sx = ix - 11
            let sy = Self.groundY - 17
            rectDual(sx, sy + 4, 8, 5, RGB(r: 130, g: 134, b: 142), RGB(r: 202, g: 218, b: 255), fg: true)
            rectDual(sx + 2, sy + 1, 6, 4, cHairOut, cHairBase, fg: true)
            rectDual(sx + 5, sy + 3, 5, 4, cSkinOut, cSkinBase, fg: true)
            rectDual(sx + 6, sy + 5, 2, 1, RGB(r: 66, g: 68, b: 74), cEyeDark, fg: true)
            rectDual(sx + 8, sy + 2, 14, 7, RGB(r: 104, g: 108, b: 118), RGB(r: 94, g: 142, b: 232), fg: true)
            return
        }

        if isOfficeDesk {
            let of = Self.outfits[2]
            let cx = ix - 6
            rectDual(cx + 4, Self.groundY - 7, 2, 5, RGB(r: 58, g: 60, b: 68), RGB(r: 78, g: 92, b: 136), fg: true)
            rectDual(cx + 1, Self.groundY - 9, 9, 2, RGB(r: 74, g: 78, b: 86), RGB(r: 96, g: 124, b: 192), fg: true)
            if isNoonNap {
                rectDual(cx - 3, Self.groundY - 21, 3, 12, RGB(r: 64, g: 68, b: 76), RGB(r: 84, g: 110, b: 178), fg: true)
                let by = Self.groundY - 26
                drawMaleHead(cx - 1, by, timeSec, closedEyes: true, headTiltX: -1)
                rectDual(cx + 1, by + 9, 7, 8, RGB(r: 186, g: 188, b: 194), of.top, fg: true)
                rectDual(cx + 4, by + 9, 2, 5, RGB(r: 90, g: 94, b: 102), of.accent, fg: true)
                rectDual(cx + 3, Self.groundY - 10, 8, 3, toGray(of.pants), of.pants, fg: true)
                rectDual(cx + 9, Self.groundY - 7, 3, 5, toGray(of.pants), of.pants, fg: true)
                drawPixelZ(cx + 9, by - 4, cNeonCyan)
                drawPixelZ(cx + 13, by - 9, cVioletStar)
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
            }
            return
        }

        if isGaming {
            let of = Self.outfits[0]
            let gx = ix - 6
            let gy = Self.groundY - 25
            drawMaleHead(gx + 1, gy, timeSec)
            rectDual(gx + 2, gy + 9, 7, 8, toGray(of.top), of.top, fg: true)
            rectDual(gx + 3, Self.groundY - 9, 8, 3, toGray(of.pants), of.pants, fg: true)
            rectDual(gx + 9, Self.groundY - 6, 3, 4, toGray(of.pants), of.pants, fg: true)
            let mash = sin(timeSec * 16) > 0 ? 0 : 1
            rectDual(gx + 11, gy + 11 + mash, 4, 3, RGB(r: 80, g: 84, b: 94), RGB(r: 52, g: 58, b: 96), fg: true)
            emitIn(gx + 12, gy + 12 + mash, cNeonPink, 0.9)
            emitIn(gx + 14, gy + 12 + mash, cNeonCyan, 0.9)
            return
        }

        let walkSin = sin(walkPhase)
        let stride = isDissolving ? walkSin : (isMoving ? walkSin : 0)
        let legSep = Int(round(stride * 3.2))
        let bx = ix - 5
        let by = Self.groundY - 24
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
        } else if isDoorOpen {
            rectDual(bx + 7, by + 10, 5, 2, toGray(ofF.top), ofF.top, fg: true)
            rectDual(bx + 12, by + 10, 2, 2, cSkinOut, cSkinBase, fg: true)
        } else {
            let armOff = Int(round(stride * 2.2))
            rectDual(bx + 7 + max(0, armOff), by + 10, 2, 6, toGray(ofF.top), ofF.top, fg: true)
            pxDual(bx + 7 + max(0, armOff), by + 16, cSkinOut, cSkinBase, fg: true)
        }
    }

    public func makeExpandedIslandCGImage(logicX: Double, timeSec: Double) -> CGImage? {
        render(logicX: logicX, timeSec: timeSec, isMoving: false, walkPhase: 0)
        let outW = 164
        let outH = 66
        var rgba = [UInt8](repeating: 0, count: outW * outH * 4)

        let centerPxX = logicX * 2.0
        let centerPxY = 50.0
        let lensRadiusPx = 31.0

        for py in 0..<outH {
            let worldY = Double(py) * (Double(Self.PH) / Double(outH))
            for px in 0..<outW {
                let relX = Double(px) - Double(outW) * 0.5
                let worldX = centerPxX + relX * 1.45
                let dy = worldY - centerPxY
                let dx = worldX - centerPxX
                let dist = hypot(dx, dy)
                let r = dist / lensRadiusPx

                let dstIdx = (py * outW + px) * 4
                if r <= 1.0 {
                    let mag = 1.16
                    let sx = centerPxX + dx / mag
                    let sy = centerPxY + dy / mag
                    var ix = Int(sx.rounded()) % Self.PW
                    if ix < 0 { ix += Self.PW }
                    let iy = max(0, min(Self.PH - 1, Int(sy.rounded())))
                    let srcIdx = (iy * Self.PW + ix) * 4

                    var cr = Double(inAlbedo[srcIdx]) + Double(inEmit[srcIdx]) * 0.85
                    var cg = Double(inAlbedo[srcIdx + 1]) + Double(inEmit[srcIdx + 1]) * 0.85
                    var cb = Double(inAlbedo[srcIdx + 2]) + Double(inEmit[srcIdx + 2]) * 0.85
                    if r > 0.74 {
                        let rim = pow((r - 0.74) / 0.26, 2.0)
                        cr += rim * 120; cg += rim * 145; cb += rim * 220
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
```

### 📄 `Widget/Info.plist`
```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>CFBundleDevelopmentRegion</key>
	<string>$(DEVELOPMENT_LANGUAGE)</string>
	<key>CFBundleExecutable</key>
	<string>$(EXECUTABLE_NAME)</string>
	<key>CFBundleIdentifier</key>
	<string>$(PRODUCT_BUNDLE_IDENTIFIER)</string>
	<key>CFBundleInfoDictionaryVersion</key>
	<string>6.0</string>
	<key>CFBundleName</key>
	<string>$(PRODUCT_NAME)</string>
	<key>CFBundlePackageType</key>
	<string>XPC!</string>
	<key>CFBundleShortVersionString</key>
	<string>$(MARKETING_VERSION)</string>
	<key>CFBundleVersion</key>
	<string>$(CURRENT_PROJECT_VERSION)</string>
	<key>NSExtension</key>
	<dict>
		<key>NSExtensionPointIdentifier</key>
		<string>com.apple.widgetkit-extension</string>
	</dict>
</dict>
</plist>
```

### 📄 `Widget/DayIslandLiveActivity.swift`
```swift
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

            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(sceneTitle)
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        Text("穿搭: \(outfit) · X=\(Int(state.logicX))")
                            .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                            .foregroundStyle(Color(red: 0.62, green: 0.76, blue: 1.0))
                    }
                }

                DynamicIslandExpandedRegion(.trailing) {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(timeStr)
                            .font(.system(size: 16, weight: .heavy, design: .monospaced))
                            .foregroundStyle(.white)
                        Text(state.isLiveMode ? "自动随时间" : "手动预览")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(state.isLiveMode ? .green : .orange)
                    }
                }

                DynamicIslandExpandedRegion(.center) {
                    if let cg = renderer.makeExpandedIslandCGImage(logicX: state.logicX, timeSec: 1.0) {
                        Image(decorative: cg, scale: 1.0)
                            .interpolation(.none)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                            .frame(height: 58)
                            .clipShape(Capsule())
                            .overlay(
                                Capsule()
                                    .strokeBorder(Color.white.opacity(0.22), lineWidth: 1)
                            )
                    }
                }

                DynamicIslandExpandedRegion(.bottom) {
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
                    .padding(.top, 2)
                }
            } compactLeading: {
                if let cg = renderer.makeCompactAvatarCGImage(logicX: state.logicX, timeSec: 1.0) {
                    Image(decorative: cg, scale: 1.0)
                        .interpolation(.none)
                        .resizable()
                        .frame(width: 22, height: 22)
                        .clipShape(Circle())
                }
            } compactTrailing: {
                Text(timeStr)
                    .font(.system(size: 12.5, weight: .bold, design: .monospaced))
                    .foregroundStyle(Color(red: 0.72, green: 0.85, blue: 1.0))
            } minimal: {
                if let cg = renderer.makeCompactAvatarCGImage(logicX: state.logicX, timeSec: 1.0) {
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

        VStack(spacing: 8) {
            HStack {
                Text(title)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(.white)
                Spacer()
                Text(timeStr)
                    .font(.system(size: 15, weight: .heavy, design: .monospaced))
                    .foregroundStyle(Color(red: 0.7, green: 0.85, blue: 1.0))
            }

            if let cg = renderer.makeExpandedIslandCGImage(logicX: state.logicX, timeSec: 1.0) {
                Image(decorative: cg, scale: 1.0)
                    .interpolation(.none)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(height: 60)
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
```

### 📄 `App/Info.plist`
```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>CFBundleDevelopmentRegion</key>
	<string>$(DEVELOPMENT_LANGUAGE)</string>
	<key>CFBundleExecutable</key>
	<string>$(EXECUTABLE_NAME)</string>
	<key>CFBundleIdentifier</key>
	<string>$(PRODUCT_BUNDLE_IDENTIFIER)</string>
	<key>CFBundleInfoDictionaryVersion</key>
	<string>6.0</string>
	<key>CFBundleName</key>
	<string>$(PRODUCT_NAME)</string>
	<key>CFBundlePackageType</key>
	<string>APPL</string>
	<key>CFBundleShortVersionString</key>
	<string>$(MARKETING_VERSION)</string>
	<key>CFBundleVersion</key>
	<string>$(CURRENT_PROJECT_VERSION)</string>
	<key>NSSupportsLiveActivities</key>
	<true/>
	<key>NSSupportsLiveActivitiesFrequentUpdates</key>
	<true/>
	<key>UILaunchScreen</key>
	<dict/>
	<key>UISupportedInterfaceOrientations</key>
	<array>
		<string>UIInterfaceOrientationPortrait</string>
		<string>UIInterfaceOrientationLandscapeLeft</string>
		<string>UIInterfaceOrientationLandscapeRight</string>
	</array>
</dict>
</plist>
```

### 📄 `App/Shaders.metal`
```metal
#include <metal_stdlib>
using namespace metal;

struct VertexOut {
    float4 position [[position]];
    float2 uv;
};

struct WorldUniforms {
    float2 size;
    float isInWorld;
    float nightFactor;
};

struct BloomUniforms {
    float2 dir;
};

struct CompositeUniforms {
    float2 logicSize;
    float lensX;
    float lensY;
    float lensR;
    float2 stretch;
    float dreamMix;
};

constexpr sampler sWrapNearest(coord::normalized, address::repeat, filter::nearest);
constexpr sampler sWrapLinear(coord::normalized, address::repeat, filter::linear);

vertex VertexOut quadVertex(uint vid [[vertex_id]]) {
    const float2 pos[6] = {
        float2(-1, -1), float2( 1, -1), float2(-1,  1),
        float2(-1,  1), float2( 1, -1), float2( 1,  1)
    };
    VertexOut out;
    out.position = float4(pos[vid], 0.0, 1.0);
    out.uv = float2(pos[vid].x * 0.5 + 0.5, 0.5 - pos[vid].y * 0.5);
    return out;
}

fragment float4 worldFragment(
    VertexOut in [[stage_in]],
    texture2d<float> albedoTex [[texture(0)]],
    texture2d<float> emitTex   [[texture(1)]],
    constant WorldUniforms& u  [[buffer(0)]]
) {
    constexpr float bayer[16] = {
         0.0/16.0,  8.0/16.0,  2.0/16.0, 10.0/16.0,
        12.0/16.0,  4.0/16.0, 14.0/16.0,  6.0/16.0,
         3.0/16.0, 11.0/16.0,  1.0/16.0,  9.0/16.0,
        15.0/16.0,  7.0/16.0, 13.0/16.0,  5.0/16.0
    };

    float2 texel = 1.0 / u.size;
    float2 uv = float2(fract(in.uv.x), clamp(in.uv.y, 0.0005, 0.9995));
    float4 base = albedoTex.sample(sWrapNearest, uv);
    float3 emit = emitTex.sample(sWrapNearest, uv).rgb;

    float fg = step(0.5, base.a);
    float nL = step(0.5, albedoTex.sample(sWrapNearest, uv + float2(-texel.x, 0.0)).a);
    float nR = step(0.5, albedoTex.sample(sWrapNearest, uv + float2( texel.x, 0.0)).a);
    float nU = step(0.5, albedoTex.sample(sWrapNearest, uv + float2(0.0, -texel.y)).a);
    float nD = step(0.5, albedoTex.sample(sWrapNearest, uv + float2(0.0,  texel.y)).a);
    float outline = (1.0 - fg) * max(max(nL, nR), max(nU, nD));

    float3 col = base.rgb;
    float h = 1.0 - clamp(uv.y, 0.0, 1.0);
    float3 warmTop = mix(float3(1.05, 1.02, 0.97), float3(1.12, 1.04, 0.92), u.isInWorld);
    float3 coolBot = mix(float3(0.85, 0.88, 0.97), float3(0.78, 0.85, 1.08), u.isInWorld);
    col *= mix(float3(1.0), mix(coolBot, warmTop, smoothstep(0.08, 0.92, h)), 0.8);

    if (outline > 0.5) {
        float3 ot = mix(float3(0.07, 0.08, 0.10), float3(0.06, 0.04, 0.14), u.isInWorld);
        col = mix(col, ot, 0.78);
    }

    int2 px = int2(fmod(floor(in.position.xy), 4.0));
    float bay = bayer[px.y * 4 + px.x] - 0.5;

    if (u.isInWorld < 0.5) {
        float lum = dot(col, float3(0.299, 0.587, 0.114));
        lum = clamp(lum + bay * 0.068, 0.0, 1.0);
        lum = floor(lum * 22.0 + 0.5) / 22.0;
        col = mix(col, float3(lum * 0.94, lum * 0.96, lum * 1.02), 0.93) + emit * 0.2;
    } else {
        float lum = dot(col, float3(0.299, 0.587, 0.114));
        col = mix(float3(lum), col, 1.32);
        col = clamp(col + bay * 0.028, 0.0, 1.0) + emit * 1.1;
    }

    col *= mix(1.0, 0.92, u.nightFactor * (1.0 - u.isInWorld));
    return float4(clamp(col, 0.0, 1.0), 1.0);
}

fragment float4 bloomFragment(
    VertexOut in [[stage_in]],
    texture2d<float> tex    [[texture(0)]],
    constant BloomUniforms& u [[buffer(0)]]
) {
    float2 uv = in.uv;
    float3 sum = tex.sample(sWrapLinear, uv).rgb * 0.227027;
    sum += tex.sample(sWrapLinear, float2(fract(uv.x + u.dir.x * 1.6), clamp(uv.y + u.dir.y * 1.6, 0.0005, 0.9995))).rgb * 0.316216;
    sum += tex.sample(sWrapLinear, float2(fract(uv.x - u.dir.x * 1.6), clamp(uv.y - u.dir.y * 1.6, 0.0005, 0.9995))).rgb * 0.316216;
    sum += tex.sample(sWrapLinear, float2(fract(uv.x + u.dir.x * 3.8), clamp(uv.y + u.dir.y * 3.8, 0.0005, 0.9995))).rgb * 0.070270;
    sum += tex.sample(sWrapLinear, float2(fract(uv.x - u.dir.x * 3.8), clamp(uv.y - u.dir.y * 3.8, 0.0005, 0.9995))).rgb * 0.070270;
    return float4(sum, 1.0);
}

static float3 sampleWorldCrisp(texture2d<float> litTex, texture2d<float> bloomTex, float2 logicPos, float2 logicSize, float bloomAmt) {
    float2 uv = float2(fract(logicPos.x / logicSize.x), clamp(logicPos.y / logicSize.y, 0.0005, 0.9995));
    return litTex.sample(sWrapNearest, uv).rgb + bloomTex.sample(sWrapLinear, uv).rgb * bloomAmt;
}

fragment float4 compositeFragment(
    VertexOut in [[stage_in]],
    texture2d<float> outWorld [[texture(0)]],
    texture2d<float> inWorld  [[texture(1)]],
    texture2d<float> outBloom [[texture(2)]],
    texture2d<float> inBloom  [[texture(3)]],
    constant CompositeUniforms& u [[buffer(0)]]
) {
    float2 logicPos = in.uv * u.logicSize;
    float dx = logicPos.x - u.lensX;
    if (dx >  u.logicSize.x * 0.5) dx -= u.logicSize.x;
    if (dx < -u.logicSize.x * 0.5) dx += u.logicSize.x;
    float dy = logicPos.y - u.lensY;

    float2 jellyOffset = float2(dx / u.stretch.x, dy / u.stretch.y);
    float dist = length(jellyOffset);
    float r = dist / u.lensR;

    float3 outCol = sampleWorldCrisp(outWorld, outBloom, logicPos, u.logicSize, 0.32);
    if (r > 1.0 && r < 1.22) {
        outCol *= (1.0 - smoothstep(1.22, 1.0, r) * 0.44);
    }
    if (r > 1.0) {
        return float4(clamp(outCol, 0.0, 1.0), 1.0);
    }

    float2 dir = dist > 0.0001 ? jellyOffset / dist : float2(0.0);
    float mag = 1.16;
    float2 center = float2(u.lensX, u.lensY);

    float3 inCol;
    if (r <= 0.68) {
        inCol = sampleWorldCrisp(inWorld, inBloom, center + float2(dx, dy) / mag, u.logicSize, 0.68);
    } else {
        float edgeT = (r - 0.68) / 0.32;
        float edgeEase = edgeT * edgeT * (3.0 - 2.0 * edgeT);
        float refractF = mix(1.0 / mag, 0.46, edgeEase);
        float2 baseOff = dir * (dist * refractF) * u.stretch;
        float2 dispVec = dir * (edgeEase * 1.45) * u.stretch;
        float cr = sampleWorldCrisp(inWorld, inBloom, center + baseOff + dispVec * 1.05, u.logicSize, 0.72).r;
        float cg = sampleWorldCrisp(inWorld, inBloom, center + baseOff, u.logicSize, 0.72).g;
        float cb = sampleWorldCrisp(inWorld, inBloom, center + baseOff - dispVec * 1.05, u.logicSize, 0.72).b;
        inCol = float3(cr, cg, cb);

        float3 glassTint = mix(float3(0.42, 0.58, 1.0), float3(0.70, 0.42, 1.0), 0.5 + 0.5 * dir.x);
        inCol = mix(inCol, inCol * 0.76 + glassTint * 0.40, edgeEase * 0.40);
    }

    if (u.dreamMix > 0.01) {
        inCol += float3(0.18, 0.14, 0.44) * ((1.0 - r * 0.45) * u.dreamMix * 0.16);
    }

    float fresnel = pow(clamp(r, 0.0, 1.0), 3.6);
    float3 rimColor = mix(float3(0.60, 0.78, 1.0), float3(0.84, 0.68, 1.0), 0.5 + 0.5 * dir.x);
    inCol += rimColor * fresnel * 0.55;

    float specDist = length((jellyOffset / u.lensR) - float2(-0.46, -0.48));
    float specArc = smoothstep(0.38, 0.02, specDist) * smoothstep(0.35, 0.85, r);
    inCol += float3(0.94, 0.97, 1.0) * specArc * 0.46;

    float rimLine = smoothstep(0.945, 0.985, r) * smoothstep(1.0, 0.985, r);
    inCol += float3(0.86, 0.93, 1.0) * rimLine * 0.68;

    return float4(clamp(mix(outCol, inCol, smoothstep(1.0, 0.97, r)), 0.0, 1.0), 1.0);
}
```

### 📄 `App/PixelIslandMetalView.swift`
```swift
import MetalKit
import SwiftUI
import simd

struct WorldUniforms {
    var size: SIMD2<Float>
    var isInWorld: Float
    var nightFactor: Float
}

struct BloomUniforms {
    var dir: SIMD2<Float>
}

struct CompositeUniforms {
    var logicSize: SIMD2<Float>
    var lensX: Float
    var lensY: Float
    var lensR: Float
    var stretch: SIMD2<Float>
    var dreamMix: Float
}

final class IslandEngineState: ObservableObject {
    @Published var logicX: Double = 23.0
    @Published var isLiveMode: Bool = false
    @Published var isDragging: Bool = false
    @Published var stretch: SIMD2<Float> = SIMD2<Float>(1.0, 1.0)
    @Published var dragTiltY: Float = 0.0

    var targetX: Double? = nil
    var vx: Double = 0
    var vStretch: SIMD2<Float> = .zero
    var walkPhase: Double = 0
    var autoPlay: Bool = false
}

struct PixelIslandMetalView: UIViewRepresentable {
    @ObservedObject var state: IslandEngineState

    func makeCoordinator() -> Coordinator {
        Coordinator(state: state)
    }

    func makeUIView(context: Context) -> MTKView {
        let view = MTKView(frame: .zero, device: MTLCreateSystemDefaultDevice())
        view.colorPixelFormat = .bgra8Unorm
        view.preferredFramesPerSecond = 60
        view.delegate = context.coordinator
        view.isPaused = false
        view.enableSetNeedsDisplay = false
        return view
    }

    func updateUIView(_ uiView: MTKView, context: Context) {}

    final class Coordinator: NSObject, MTKViewDelegate {
        private let state: IslandEngineState
        private let renderer = PixelSceneRenderer()
        private let device: MTLDevice?
        private let queue: MTLCommandQueue?

        private var psoWorld: MTLRenderPipelineState?
        private var psoBloom: MTLRenderPipelineState?
        private var psoComp: MTLRenderPipelineState?

        private var texOutAlbedo: MTLTexture?
        private var texOutEmit: MTLTexture?
        private var texInAlbedo: MTLTexture?
        private var texInEmit: MTLTexture?

        private var fboOutLit: MTLTexture?
        private var fboInLit: MTLTexture?
        private var fboBloomTmp: MTLTexture?
        private var fboOutBloom: MTLTexture?
        private var fboInBloom: MTLTexture?

        private var lastTime = CACurrentMediaTime()

        init(state: IslandEngineState) {
            self.state = state
            self.device = MTLCreateSystemDefaultDevice()
            self.queue = device?.makeCommandQueue()
            super.init()
            setupMetal()
        }

        private func makeTex(usage: MTLTextureUsage) -> MTLTexture? {
            guard let device else { return nil }
            let desc = MTLTextureDescriptor.texture2DDescriptor(
                pixelFormat: .rgba8Unorm,
                width: PixelSceneRenderer.PW,
                height: PixelSceneRenderer.PH,
                mipmapped: false
            )
            desc.usage = usage
            return device.makeTexture(descriptor: desc)
        }

        private func setupMetal() {
            guard let device, let lib = device.makeDefaultLibrary() else { return }

            let makePSO = { (fragName: String, format: MTLPixelFormat) -> MTLRenderPipelineState? in
                let desc = MTLRenderPipelineDescriptor()
                desc.vertexFunction = lib.makeFunction(name: "quadVertex")
                desc.fragmentFunction = lib.makeFunction(name: fragName)
                desc.colorAttachments[0].pixelFormat = format
                return try? device.makeRenderPipelineState(descriptor: desc)
            }

            psoWorld = makePSO("worldFragment", .rgba8Unorm)
            psoBloom = makePSO("bloomFragment", .rgba8Unorm)
            psoComp  = makePSO("compositeFragment", .bgra8Unorm)

            texOutAlbedo = makeTex(usage: .shaderRead)
            texOutEmit   = makeTex(usage: .shaderRead)
            texInAlbedo  = makeTex(usage: .shaderRead)
            texInEmit    = makeTex(usage: .shaderRead)

            fboOutLit   = makeTex(usage: [.shaderRead, .renderTarget])
            fboInLit    = makeTex(usage: [.shaderRead, .renderTarget])
            fboBloomTmp = makeTex(usage: [.shaderRead, .renderTarget])
            fboOutBloom = makeTex(usage: [.shaderRead, .renderTarget])
            fboInBloom  = makeTex(usage: [.shaderRead, .renderTarget])
        }

        func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

        func draw(in view: MTKView) {
            guard let queue,
                  let drawable = view.currentDrawable,
                  let psoWorld, let psoBloom, let psoComp,
                  let texOutAlbedo, let texOutEmit, let texInAlbedo, let texInEmit,
                  let fboOutLit, let fboInLit, let fboBloomTmp, let fboOutBloom, let fboInBloom,
                  let cmd = queue.makeCommandBuffer()
            else { return }

            let now = CACurrentMediaTime()
            let dt = min(0.05, now - lastTime)
            lastTime = now

            if !state.isDragging {
                if state.isLiveMode {
                    let liveX = DaySchedule.logicX(for: Date())
                    let d = DaySchedule.periodicDelta(from: state.logicX, to: liveX)
                    state.logicX = DaySchedule.wrapX(state.logicX + d * min(1.0, dt * 6.0))
                    state.vx = 0
                } else if state.autoPlay {
                    state.vx += (7.5 - state.vx) * min(1.0, dt * 6.0)
                    state.logicX = DaySchedule.wrapX(state.logicX + state.vx * dt)
                } else if let target = state.targetX {
                    let d = DaySchedule.periodicDelta(from: state.logicX, to: target)
                    if abs(d) < 0.06 && abs(state.vx) < 0.4 {
                        state.logicX = target
                        state.vx = 0
                        state.targetX = nil
                    } else {
                        state.vx += d * 14.0 * dt
                        state.vx *= pow(0.06, dt)
                        state.logicX = DaySchedule.wrapX(state.logicX + state.vx * dt)
                    }
                } else {
                    state.vx *= pow(0.018, dt)
                    state.logicX = DaySchedule.wrapX(state.logicX + state.vx * dt)
                }

                let speed = Float(abs(state.vx))
                let tSX: Float = 1.0 + min(0.16, speed * 0.0036)
                let tSY: Float = 1.0 - min(0.10, speed * 0.0022)
                let k: Float = 155.0
                let damp: Float = 11.5
                state.vStretch.x += ((tSX - state.stretch.x) * k - state.vStretch.x * damp) * Float(dt)
                state.vStretch.y += ((tSY - state.stretch.y) * k - state.vStretch.y * damp) * Float(dt)
                state.stretch.x = max(0.78, min(1.28, state.stretch.x + state.vStretch.x * Float(dt)))
                state.stretch.y = max(0.78, min(1.28, state.stretch.y + state.vStretch.y * Float(dt)))
            }

            let speed = abs(state.vx)
            let isMoving = speed > 1.0
            if isMoving { state.walkPhase += speed * dt * 0.62 }

            renderer.render(logicX: state.logicX, timeSec: now, isMoving: isMoving, walkPhase: state.walkPhase)

            let region = MTLRegionMake2D(0, 0, PixelSceneRenderer.PW, PixelSceneRenderer.PH)
            let bpr = PixelSceneRenderer.PW * 4
            texOutAlbedo.replace(region: region, mipmapLevel: 0, withBytes: renderer.outAlbedo, bytesPerRow: bpr)
            texOutEmit.replace(region: region, mipmapLevel: 0, withBytes: renderer.outEmit, bytesPerRow: bpr)
            texInAlbedo.replace(region: region, mipmapLevel: 0, withBytes: renderer.inAlbedo, bytesPerRow: bpr)
            texInEmit.replace(region: region, mipmapLevel: 0, withBytes: renderer.inEmit, bytesPerRow: bpr)

            let mins = DaySchedule.minutes(at: state.logicX)
            let nightFactor = Float(max(0, min(1, (mins - 1110) / 260)))
            let dreamMix = Float(max(0, min(1, (mins - 1350) / 40)))

            encodeWorldPass(cmd: cmd, pso: psoWorld, target: fboOutLit, albedo: texOutAlbedo, emit: texOutEmit, isInWorld: 0, nightFactor: nightFactor)
            encodeWorldPass(cmd: cmd, pso: psoWorld, target: fboInLit,  albedo: texInAlbedo,  emit: texInEmit,  isInWorld: 1, nightFactor: nightFactor)

            encodeBloom(cmd: cmd, pso: psoBloom, src: texOutEmit, tmp: fboBloomTmp, dst: fboOutBloom)
            encodeBloom(cmd: cmd, pso: psoBloom, src: texInEmit,  tmp: fboBloomTmp, dst: fboInBloom)

            if let rpd = view.currentRenderPassDescriptor,
               let enc = cmd.makeRenderCommandEncoder(descriptor: rpd) {
                enc.setRenderPipelineState(psoComp)
                enc.setFragmentTexture(fboOutLit, index: 0)
                enc.setFragmentTexture(fboInLit, index: 1)
                enc.setFragmentTexture(fboOutBloom, index: 2)
                enc.setFragmentTexture(fboInBloom, index: 3)
                var u = CompositeUniforms(
                    logicSize: SIMD2<Float>(Float(DaySchedule.logicWidth), Float(DaySchedule.logicHeight)),
                    lensX: Float(state.logicX),
                    lensY: 25.0 + state.dragTiltY,
                    lensR: 23.8,
                    stretch: state.stretch,
                    dreamMix: dreamMix
                )
                enc.setFragmentBytes(&u, length: MemoryLayout<CompositeUniforms>.stride, index: 0)
                enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 6)
                enc.endEncoding()
            }

            cmd.present(drawable)
            cmd.commit()
        }

        private func encodeWorldPass(cmd: MTLCommandBuffer, pso: MTLRenderPipelineState, target: MTLTexture, albedo: MTLTexture, emit: MTLTexture, isInWorld: Float, nightFactor: Float) {
            let rpd = MTLRenderPassDescriptor()
            rpd.colorAttachments[0].texture = target
            rpd.colorAttachments[0].loadAction = .dontCare
            rpd.colorAttachments[0].storeAction = .store
            guard let enc = cmd.makeRenderCommandEncoder(descriptor: rpd) else { return }
            enc.setRenderPipelineState(pso)
            enc.setFragmentTexture(albedo, index: 0)
            enc.setFragmentTexture(emit, index: 1)
            var u = WorldUniforms(
                size: SIMD2<Float>(Float(PixelSceneRenderer.PW), Float(PixelSceneRenderer.PH)),
                isInWorld: isInWorld,
                nightFactor: nightFactor
            )
            enc.setFragmentBytes(&u, length: MemoryLayout<WorldUniforms>.stride, index: 0)
            enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 6)
            enc.endEncoding()
        }

        private func encodeBloom(cmd: MTLCommandBuffer, pso: MTLRenderPipelineState, src: MTLTexture, tmp: MTLTexture, dst: MTLTexture) {
            let pw = Float(PixelSceneRenderer.PW)
            let ph = Float(PixelSceneRenderer.PH)
            for (inTex, outTex, dir) in [
                (src, tmp, SIMD2<Float>(1.0 / pw, 0)),
                (tmp, dst, SIMD2<Float>(0, 1.0 / ph))
            ] {
                let rpd = MTLRenderPassDescriptor()
                rpd.colorAttachments[0].texture = outTex
                rpd.colorAttachments[0].loadAction = .dontCare
                rpd.colorAttachments[0].storeAction = .store
                guard let enc = cmd.makeRenderCommandEncoder(descriptor: rpd) else { continue }
                enc.setRenderPipelineState(pso)
                enc.setFragmentTexture(inTex, index: 0)
                var u = BloomUniforms(dir: dir)
                enc.setFragmentBytes(&u, length: MemoryLayout<BloomUniforms>.stride, index: 0)
                enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 6)
                enc.endEncoding()
            }
        }
    }
}
```

### 📄 `App/ContentView.swift`
```swift
import ActivityKit
import SwiftUI

struct ContentView: View {
    @StateObject private var state = IslandEngineState()
    @State private var dragStartX: Double = 23.0
    @State private var lastDragX: CGFloat = 0
    @State private var statusMessage: String = "点击下方开启系统灵动岛，支持桌面长按直接点按切幕"
    @State private var activeActivityId: String?

    private let timer = Timer.publish(every: 15, on: .main, in: .common).autoconnect()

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
                            state.isLiveMode.toggle()
                            if state.isLiveMode {
                                state.autoPlay = false
                                state.logicX = DaySchedule.logicX(for: Date())
                            }
                            Task { await pushToLiveActivity() }
                        } label: {
                            Label(state.isLiveMode ? "已随真实时间" : "同步真实时间", systemImage: "clock.fill")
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
        .onReceive(timer) { _ in
            if state.isLiveMode {
                Task { await pushToLiveActivity() }
            }
        }
    }

    private func startOrUpdateLiveActivity() async {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            statusMessage = "请先在 iPhone 设置中开启本 App 的「实时活动」权限"
            return
        }
        let contentState = DayIslandAttributes.ContentState(
            logicX: state.logicX,
            isLiveMode: state.isLiveMode
        )
        if let existing = Activity<DayIslandAttributes>.activities.first {
            await existing.update(ActivityContent(state: contentState, staleDate: nil))
            activeActivityId = existing.id
            statusMessage = "灵动岛已更新！返回桌面长按顶部药丸可直接点按切幕"
        } else {
            do {
                let act = try Activity.request(
                    attributes: DayIslandAttributes(),
                    content: ActivityContent(state: contentState, staleDate: nil),
                    pushType: nil
                )
                activeActivityId = act.id
                statusMessage = "灵动岛已开启！返回桌面即可看到顶部像素小人"
            } catch {
                statusMessage = "开启失败：\(error.localizedDescription)"
            }
        }
    }

    private func pushToLiveActivity(explicitX: Double? = nil) async {
        let targetX = explicitX ?? state.logicX
        let contentState = DayIslandAttributes.ContentState(
            logicX: targetX,
            isLiveMode: state.isLiveMode
        )
        for act in Activity<DayIslandAttributes>.activities {
            await act.update(ActivityContent(state: contentState, staleDate: nil))
            activeActivityId = act.id
        }
    }
}
```

### 📄 `App/PixelDayIslandApp.swift`
```swift
import SwiftUI

@main
struct PixelDayIslandApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}
```

---

## 四、GitHub Actions 云端打包与 Windows 侧载安装

1. **上传到 GitHub 并自动构建**：
   ```bash
   git init
   git add .
   git commit -m "feat: pixel dynamic island"
   git branch -M main
   git remote add origin https://github.com/你的用户名/PixelDayIsland.git
   git push -u origin main
   ```
   进入仓库 **Actions** 页面，等待约 2 分钟构建完成，下载产物 `PixelDayIsland-unsigned-ipa.zip`，解压得到 `PixelDayIsland-unsigned.ipa`。

2. **Windows 签名并安装到 iPhone**：
   * 电脑安装苹果官网版 iTunes 与 **Sideloadly**（或 **SideStore**）；
   * USB 连接 iPhone，拖入 `PixelDayIsland-unsigned.ipa`，输入 Apple ID 进行本地签名安装；
   * 若使用 AltStore / SideStore，弹窗询问扩展时务必选择 **Keep App Extensions**，否则灵动岛组件不会被签入。

3. **手机端使用**：
   * 前往 `设置 → 通用 → VPN与设备管理` 信任开发者证书；
   * 打开 `PixelDayIsland` App 点击 **「开启桌面灵动岛」**；
   * 回到桌面，**长按顶部灵动岛展开**，即可直接点按 **`◀ 上一幕` / `同步时间` / `下一幕 ▶`**；点击灵动岛空白处进入 App，即可手指搓动 60fps 果冻透镜与传送门。