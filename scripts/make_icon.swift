#!/usr/bin/env swift
import AppKit

// 產生 AstroGrep 的 App 圖示：沿用原版圖示設計（橘色圓形 + 白色雙筒望遠鏡），
// 以向量方式重繪，讓 16～1024 各種尺寸都清晰。
// 形狀座標取自原版 AstroGrep_256x256.png（放大 4 倍到 1024 設計空間）。
// 用法：swift scripts/make_icon.swift <輸出.iconset 資料夾>

guard CommandLine.arguments.count >= 2 else {
    print("用法：swift make_icon.swift <輸出.iconset 資料夾>")
    exit(1)
}
let outDir = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
try? FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)

/// 原版圖示的橘色 #FD9200
let orange = NSColor(srgbRed: 253.0 / 255.0, green: 146.0 / 255.0, blue: 0.0, alpha: 1.0)
let white = NSColor.white

/// 將「左上原點」座標（1024 設計空間）轉成 AppKit 的左下原點
func p(_ x: CGFloat, _ yFromTop: CGFloat) -> NSPoint {
    NSPoint(x: x, y: 1024 - yFromTop)
}

func render(pixelSize: Int) -> NSBitmapImageRep? {
    guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixelSize, pixelsHigh: pixelSize,
                                     bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                     colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0),
          let ctx = NSGraphicsContext(bitmapImageRep: rep) else { return nil }
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = ctx
    // 以 1024 為設計座標，縮放到實際像素
    ctx.cgContext.scaleBy(x: CGFloat(pixelSize) / 1024.0, y: CGFloat(pixelSize) / 1024.0)

    // 1. 橘色圓形（填滿整個畫布）
    orange.setFill()
    NSBezierPath(ovalIn: NSRect(x: 0, y: 0, width: 1024, height: 1024)).fill()

    // 2. 白色望遠鏡（以原版 256px 圖示量測的形狀）
    white.setFill()

    // 左右目鏡（上方兩個小矩形）
    NSBezierPath(rect: NSRect(x: p(356, 300).x, y: p(356, 300).y, width: 116, height: 92)).fill()
    NSBezierPath(rect: NSRect(x: p(568, 300).x, y: p(568, 300).y, width: 128, height: 92)).fill()

    // 中央橋接
    NSBezierPath(rect: NSRect(x: p(496, 524).x, y: p(496, 524).y, width: 44, height: 196)).fill()

    // 左鏡筒：外側斜邊往下延伸，內側下緣往內縮
    let leftWing = NSBezierPath()
    leftWing.move(to: p(289, 328))
    leftWing.line(to: p(470, 328))
    leftWing.line(to: p(470, 540))
    leftWing.line(to: p(420, 558))
    leftWing.line(to: p(418, 776))
    leftWing.line(to: p(220, 776))
    leftWing.line(to: p(220, 608))
    leftWing.close()
    leftWing.fill()

    // 右鏡筒（鏡射左側，採原版量測值）
    let rightWing = NSBezierPath()
    rightWing.move(to: p(568, 328))
    rightWing.line(to: p(748, 328))
    rightWing.line(to: p(816, 608))
    rightWing.line(to: p(816, 776))
    rightWing.line(to: p(620, 776))
    rightWing.line(to: p(618, 558))
    rightWing.line(to: p(568, 540))
    rightWing.close()
    rightWing.fill()

    NSGraphicsContext.restoreGraphicsState()
    return rep
}

let outputs: [(String, Int)] = [
    ("icon_16x16.png", 16), ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32), ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128), ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256), ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512), ("icon_512x512@2x.png", 1024),
]
for (name, size) in outputs {
    guard let rep = render(pixelSize: size), let data = rep.representation(using: .png, properties: [:]) else {
        print("產生 \(name) 失敗")
        exit(1)
    }
    try! data.write(to: outDir.appendingPathComponent(name))
}
print("圖示已產生：\(outDir.path)")
