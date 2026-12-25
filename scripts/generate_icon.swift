import AppKit
import Foundation

// 直接生成标准 Apple .icns 图标文件（内嵌多尺寸 PNG 块：ic11/ic07/ic08/ic09/ic10）
let outputIcnsPath = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "/tmp/AppIcon.icns"

func renderIcon(pixelSize: Int, pointSize: Int) -> Data? {
    let size = CGFloat(pixelSize)
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: pixelSize,
        pixelsHigh: pixelSize,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ) else { return nil }
    rep.size = NSSize(width: pointSize, height: pointSize)

    NSGraphicsContext.saveGraphicsState()
    guard let ctx = NSGraphicsContext(bitmapImageRep: rep) else { return nil }
    NSGraphicsContext.current = ctx
    let cg = ctx.cgContext

    let pad = size * 0.08
    let cardRect = CGRect(x: pad, y: pad, width: size - pad * 2, height: size - pad * 2)
    let corner = size * 0.22

    // 深色金属质感圆角底板
    let bgPath = CGPath(roundedRect: cardRect, cornerWidth: corner, cornerHeight: corner, transform: nil)
    cg.saveGState()
    cg.addPath(bgPath)
    cg.clip()

    let colors = [
        CGColor(red: 0.09, green: 0.12, blue: 0.18, alpha: 1.0),
        CGColor(red: 0.15, green: 0.19, blue: 0.27, alpha: 1.0)
    ] as CFArray
    if let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1]) {
        cg.drawLinearGradient(grad, start: CGPoint(x: 0, y: size), end: CGPoint(x: size, y: 0), options: [])
    }
    cg.restoreGState()

    // 4 × 25% 四象限圆环扇区
    let center = CGPoint(x: size * 0.5, y: size * 0.5)
    let outerR = size * 0.31
    let innerR = size * 0.155
    let gapAngle: CGFloat = 0.06

    let quadrantColors: [CGColor] = [
        CGColor(red: 0.22, green: 0.53, blue: 0.96, alpha: 1.0), // 股票 Blue
        CGColor(red: 0.12, green: 0.72, blue: 0.58, alpha: 1.0), // 长债 Emerald
        CGColor(red: 0.48, green: 0.55, blue: 0.74, alpha: 1.0), // 现金 Slate
        CGColor(red: 0.94, green: 0.68, blue: 0.16, alpha: 1.0)  // 黄金 Gold
    ]

    for i in 0..<4 {
        let startA = CGFloat(i) * (.pi / 2) + gapAngle
        let endA = CGFloat(i + 1) * (.pi / 2) - gapAngle
        let path = CGMutablePath()
        path.addArc(center: center, radius: outerR, startAngle: startA, endAngle: endA, clockwise: false)
        path.addArc(center: center, radius: innerR, startAngle: endA, endAngle: startA, clockwise: true)
        path.closeSubpath()

        cg.setFillColor(quadrantColors[i])
        cg.addPath(path)
        cg.fillPath()
    }

    // 中心金色盾心圆点（代表 25% 防火墙平衡点）
    let coreR = size * 0.075
    let coreRect = CGRect(x: center.x - coreR, y: center.y - coreR, width: coreR * 2, height: coreR * 2)
    cg.setFillColor(CGColor(red: 0.98, green: 0.95, blue: 0.86, alpha: 1.0))
    cg.fillEllipse(in: coreRect)

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])
}

let icnsChunks: [(tag: String, px: Int, pt: Int)] = [
    ("ic11", 32, 16),
    ("ic12", 64, 32),
    ("ic07", 128, 128),
    ("ic08", 256, 256),
    ("ic09", 512, 512),
    ("ic10", 1024, 512)
]

func appendUInt32BE(_ value: UInt32, to data: inout Data) {
    var be = value.bigEndian
    withUnsafeBytes(of: &be) { data.append(contentsOf: $0) }
}

var bodyData = Data()
for chunk in icnsChunks {
    if let pngData = renderIcon(pixelSize: chunk.px, pointSize: chunk.pt),
       let tagBytes = chunk.tag.data(using: .ascii), tagBytes.count == 4 {
        bodyData.append(tagBytes)
        appendUInt32BE(UInt32(8 + pngData.count), to: &bodyData)
        bodyData.append(pngData)
    }
}

var icnsData = Data()
icnsData.append("icns".data(using: .ascii)!)
appendUInt32BE(UInt32(8 + bodyData.count), to: &icnsData)
icnsData.append(bodyData)

let outURL = URL(fileURLWithPath: outputIcnsPath)
try FileManager.default.createDirectory(at: outURL.deletingLastPathComponent(), withIntermediateDirectories: true)
try icnsData.write(to: outURL, options: .atomic)
print("Generated AppIcon.icns (\(icnsData.count) bytes) at \(outputIcnsPath)")
