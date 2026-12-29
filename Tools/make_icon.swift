import AppKit
import CoreGraphics

// 生成 EnvSight 应用图标：深色森林圆角方块 + 薄荷色命令条与放大镜（与 BrandMark 同一视觉语言）。
let size = 1024
let colorSpace = CGColorSpaceCreateDeviceRGB()
guard let ctx = CGContext(
    data: nil, width: size, height: size,
    bitsPerComponent: 8, bytesPerRow: 0, space: colorSpace,
    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
) else { fatalError("context") }

ctx.setAllowsAntialiasing(true)
ctx.setShouldAntialias(true)

let W = CGFloat(size)
let H = CGFloat(size)

// 1. 背景圆角方块
let inset: CGFloat = 72
let bgRect = CGRect(x: inset, y: inset, width: W - inset * 2, height: H - inset * 2)
let bgPath = CGPath(roundedRect: bgRect, cornerWidth: 202, cornerHeight: 202, transform: nil)

ctx.saveGState()
ctx.addPath(bgPath)
ctx.clip()
let bgColors = [
    CGColor(srgbRed: 0.105, green: 0.255, blue: 0.215, alpha: 1),
    CGColor(srgbRed: 0.055, green: 0.130, blue: 0.108, alpha: 1),
    CGColor(srgbRed: 0.022, green: 0.050, blue: 0.042, alpha: 1)
] as CFArray
let bgLocations: [CGFloat] = [0.0, 0.5, 1.0]
if let gradient = CGGradient(colorsSpace: colorSpace, colors: bgColors, locations: bgLocations) {
    ctx.drawLinearGradient(
        gradient,
        start: CGPoint(x: W * 0.5, y: H * 0.94),
        end: CGPoint(x: W * 0.5, y: H * 0.08),
        options: []
    )
}
// 顶部与右下柔和光晕
if let glow = CGGradient(
    colorsSpace: colorSpace,
    colors: [
        CGColor(srgbRed: 0.30, green: 0.86, blue: 0.73, alpha: 0.16),
        CGColor(srgbRed: 0.30, green: 0.86, blue: 0.73, alpha: 0.0)
    ] as CFArray,
    locations: [0, 1]
) {
    ctx.drawRadialGradient(glow, startCenter: CGPoint(x: W * 0.5, y: H * 0.90), startRadius: 0, endCenter: CGPoint(x: W * 0.5, y: H * 0.90), endRadius: 540, options: [])
}
if let glow2 = CGGradient(
    colorsSpace: colorSpace,
    colors: [
        CGColor(srgbRed: 0.30, green: 0.86, blue: 0.73, alpha: 0.10),
        CGColor(srgbRed: 0.30, green: 0.86, blue: 0.73, alpha: 0.0)
    ] as CFArray,
    locations: [0, 1]
) {
    ctx.drawRadialGradient(glow2, startCenter: CGPoint(x: W * 0.68, y: H * 0.42), startRadius: 0, endCenter: CGPoint(x: W * 0.68, y: H * 0.42), endRadius: 360, options: [])
}
ctx.restoreGState()

// 描边高光
ctx.addPath(bgPath)
ctx.setStrokeColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.12))
ctx.setLineWidth(8)
ctx.strokePath()

// 2. 命令条（三行提示符条）与放大镜，直接沿用 BrandMark 比例
let mint = CGColor(srgbRed: 0.298, green: 0.859, blue: 0.725, alpha: 1)
let mintSoft = CGColor(srgbRed: 0.298, green: 0.859, blue: 0.725, alpha: 0.85)
let mintDim = CGColor(srgbRed: 0.298, green: 0.859, blue: 0.725, alpha: 0.62)

// 注意：CoreGraphics 原点在左下角；这里把 BrandMark 的“距顶部比例”翻转成 y 坐标。
let barSpecs: [(topCenter: CGFloat, width: CGFloat, color: CGColor)] = [
    (0.30, 0.17, mint),
    (0.50, 0.25, mintSoft),
    (0.70, 0.14, mintDim)
]
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -10), blur: 28, color: CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 0.35))
for spec in barSpecs {
    let barHeight = 0.072 * H
    let x = 0.16 * W
    let y = H - spec.topCenter * H - barHeight / 2
    let rect = CGRect(x: x, y: y, width: spec.width * W, height: barHeight)
    ctx.addPath(CGPath(roundedRect: rect, cornerWidth: barHeight / 2, cornerHeight: barHeight / 2, transform: nil))
    ctx.setFillColor(spec.color)
    ctx.fillPath()
}
ctx.restoreGState()

// 3. 放大镜
let center = CGPoint(x: 0.665 * W, y: H - 0.43 * H)
let radius = 0.16 * W
let ringWidth = 0.072 * W
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -10), blur: 30, color: CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 0.38))
ctx.setStrokeColor(mint)
ctx.setLineWidth(ringWidth)
ctx.strokeEllipse(in: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))

// 手柄
let handleStart = CGPoint(x: center.x + radius * 0.72, y: center.y - radius * 0.72)
let handleEnd = CGPoint(x: 0.855 * W, y: H - 0.725 * H)
ctx.setStrokeColor(mint)
ctx.setLineWidth(0.078 * W)
ctx.setLineCap(.round)
ctx.move(to: handleStart)
ctx.addLine(to: handleEnd)
ctx.strokePath()

// 镜片中心圆点
let dotRadius = 0.048 * W
ctx.setFillColor(mint)
ctx.fillEllipse(in: CGRect(x: center.x - dotRadius, y: center.y - dotRadius, width: dotRadius * 2, height: dotRadius * 2))
ctx.restoreGState()

// 4. 写出 PNG
guard let image = ctx.makeImage() else { fatalError("image") }
let rep = NSBitmapImageRep(cgImage: image)
guard let png = rep.representation(using: .png, properties: [:]) else { fatalError("png") }
let out = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "/tmp/envsight_icon_1024.png"
try! png.write(to: URL(fileURLWithPath: out))
print("wrote", out)
