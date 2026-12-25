import AppKit
import Foundation

// 直接生成标准 Apple .icns 图标文件（macOS 26 Liquid Glass 多层高光黑曜石宝石质感）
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
    let rgb = CGColorSpaceCreateDeviceRGB()

    let pad = size * 0.085
    let cardRect = CGRect(x: pad, y: pad, width: size - pad * 2, height: size - pad * 2)
    let corner = size * 0.225
    let bgPath = CGPath(roundedRect: cardRect, cornerWidth: corner, cornerHeight: corner, transform: nil)

    // 外投影
    cg.saveGState()
    cg.setShadow(
        offset: CGSize(width: 0, height: -size * 0.02),
        blur: size * 0.05,
        color: CGColor(red: 0, green: 0, blue: 0, alpha: 0.42)
    )
    cg.setFillColor(CGColor(red: 0.04, green: 0.06, blue: 0.11, alpha: 1.0))
    cg.addPath(bgPath)
    cg.fillPath()
    cg.restoreGState()

    // 1. 黑曜石深空底板 + 极光折射层
    cg.saveGState()
    cg.addPath(bgPath)
    cg.clip()

    let bgColors = [
        CGColor(red: 0.05, green: 0.08, blue: 0.15, alpha: 1.0),
        CGColor(red: 0.08, green: 0.12, blue: 0.21, alpha: 1.0),
        CGColor(red: 0.04, green: 0.06, blue: 0.11, alpha: 1.0)
    ] as CFArray
    if let grad = CGGradient(colorsSpace: rgb, colors: bgColors, locations: [0.0, 0.5, 1.0]) {
        cg.drawLinearGradient(grad, start: CGPoint(x: 0, y: size), end: CGPoint(x: size, y: 0), options: [])
    }

    // 左上蓝宝石环境高光
    let glowColors = [
        CGColor(red: 0.25, green: 0.58, blue: 1.0, alpha: 0.30),
        CGColor(red: 0.25, green: 0.58, blue: 1.0, alpha: 0.0)
    ] as CFArray
    if let radial = CGGradient(colorsSpace: rgb, colors: glowColors, locations: [0, 1]) {
        cg.drawRadialGradient(
            radial,
            startCenter: CGPoint(x: size * 0.26, y: size * 0.78),
            startRadius: 0,
            endCenter: CGPoint(x: size * 0.26, y: size * 0.78),
            endRadius: size * 0.55,
            options: []
        )
    }

    // 顶部 Liquid Glass 弧面镜面折射
    let sheenRect = CGRect(x: pad, y: size * 0.52, width: size - pad * 2, height: size * 0.45)
    let sheenPath = CGPath(ellipseIn: sheenRect, transform: nil)
    cg.saveGState()
    cg.addPath(sheenPath)
    cg.clip()
    let sheenColors = [
        CGColor(red: 1, green: 1, blue: 1, alpha: 0.14),
        CGColor(red: 1, green: 1, blue: 1, alpha: 0.01)
    ] as CFArray
    if let sheenGrad = CGGradient(colorsSpace: rgb, colors: sheenColors, locations: [0, 1]) {
        cg.drawLinearGradient(
            sheenGrad,
            start: CGPoint(x: size * 0.5, y: size * 0.92),
            end: CGPoint(x: size * 0.5, y: size * 0.52),
            options: []
        )
    }
    cg.restoreGState()

    // 2. 4 × 25% 宝石圆角星环
    let center = CGPoint(x: size * 0.5, y: size * 0.5)
    let ringRadius = size * 0.235
    let ringThickness = size * 0.115
    let gapAngle: CGFloat = 0.20

    let quadrantGradients: [(CGColor, CGColor)] = [
        // 右上：股票 Sapphire
        (CGColor(red: 0.36, green: 0.66, blue: 1.00, alpha: 1.0),
         CGColor(red: 0.20, green: 0.46, blue: 0.96, alpha: 1.0)),
        // 左上：黄金 Bullion Gold
        (CGColor(red: 1.00, green: 0.80, blue: 0.28, alpha: 1.0),
         CGColor(red: 0.92, green: 0.56, blue: 0.10, alpha: 1.0)),
        // 左下：现金 Arctic Cyan
        (CGColor(red: 0.36, green: 0.82, blue: 0.98, alpha: 1.0),
         CGColor(red: 0.18, green: 0.56, blue: 0.86, alpha: 1.0)),
        // 右下：长债 Jade Emerald
        (CGColor(red: 0.22, green: 0.88, blue: 0.66, alpha: 1.0),
         CGColor(red: 0.08, green: 0.64, blue: 0.48, alpha: 1.0))
    ]

    for i in 0..<4 {
        let startA = CGFloat(i) * (.pi / 2) + gapAngle
        let endA = CGFloat(i + 1) * (.pi / 2) - gapAngle

        let arcStroke = CGMutablePath()
        arcStroke.addArc(center: center, radius: ringRadius, startAngle: startA, endAngle: endA, clockwise: false)
        let strokedArc = arcStroke.copy(
            strokingWithWidth: ringThickness,
            lineCap: .round,
            lineJoin: .round,
            miterLimit: 4
        )

        cg.saveGState()
        cg.setShadow(
            offset: CGSize(width: 0, height: -size * 0.008),
            blur: size * 0.025,
            color: quadrantGradients[i].0.copy(alpha: 0.45)
        )
        cg.addPath(strokedArc)
        cg.setFillColor(quadrantGradients[i].0)
        cg.fillPath()
        cg.restoreGState()

        cg.saveGState()
        cg.addPath(strokedArc)
        cg.clip()
        let segColors = [quadrantGradients[i].0, quadrantGradients[i].1] as CFArray
        if let segGrad = CGGradient(colorsSpace: rgb, colors: segColors, locations: [0, 1]) {
            cg.drawLinearGradient(
                segGrad,
                start: CGPoint(x: center.x - ringRadius, y: center.y + ringRadius),
                end: CGPoint(x: center.x + ringRadius, y: center.y - ringRadius),
                options: []
            )
        }
        cg.restoreGState()
    }

    // 3. 中心玻璃盾核徽章（象征 25% 靶心防火墙）
    let coreR = size * 0.072
    let coreRect = CGRect(x: center.x - coreR, y: center.y - coreR, width: coreR * 2, height: coreR * 2)
    cg.saveGState()
    cg.setShadow(
        offset: .zero,
        blur: size * 0.03,
        color: CGColor(red: 1.0, green: 0.88, blue: 0.55, alpha: 0.55)
    )
    let coreColors = [
        CGColor(red: 1.0, green: 0.98, blue: 0.92, alpha: 1.0),
        CGColor(red: 0.96, green: 0.84, blue: 0.52, alpha: 1.0)
    ] as CFArray
    cg.addEllipse(in: coreRect)
    cg.clip()
    if let coreGrad = CGGradient(colorsSpace: rgb, colors: coreColors, locations: [0, 1]) {
        cg.drawLinearGradient(
            coreGrad,
            start: CGPoint(x: center.x, y: center.y + coreR),
            end: CGPoint(x: center.x, y: center.y - coreR),
            options: []
        )
    }
    cg.restoreGState()

    // 4. Liquid Glass 顶光镜面内边框
    let insetRect = cardRect.insetBy(dx: max(0.8, size * 0.004), dy: max(0.8, size * 0.004))
    let rimPath = CGPath(roundedRect: insetRect, cornerWidth: corner * 0.98, cornerHeight: corner * 0.98, transform: nil)
    cg.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.24))
    cg.setLineWidth(max(1.0, size * 0.007))
    cg.addPath(rimPath)
    cg.strokePath()

    cg.restoreGState()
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
print("Generated Liquid Glass AppIcon.icns (\(icnsData.count) bytes) at \(outputIcnsPath)")
