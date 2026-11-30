import AppKit
import CoreGraphics
import Foundation

let outputDir = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "."
let iconsetPath = (outputDir as NSString).appendingPathComponent("AppIcon.iconset")
let icnsPath = (outputDir as NSString).appendingPathComponent("AppIcon.icns")

let fm = FileManager.default
try? fm.removeItem(atPath: iconsetPath)
try fm.createDirectory(atPath: iconsetPath, withIntermediateDirectories: true)

func drawIcon(pixelSize: Int) -> Data? {
    guard let bitmap = NSBitmapImageRep(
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

    NSGraphicsContext.saveGraphicsState()
    defer { NSGraphicsContext.restoreGraphicsState() }

    guard let nsCtx = NSGraphicsContext(bitmapImageRep: bitmap) else { return nil }
    NSGraphicsContext.current = nsCtx
    let cg = nsCtx.cgContext
    let s = CGFloat(pixelSize)

    cg.clear(CGRect(x: 0, y: 0, width: s, height: s))

    // Apple HIG macOS squircle inset (~80.5% of canvas)
    let inset = s * 0.098
    let bodyRect = CGRect(x: inset, y: inset, width: s - inset * 2, height: s - inset * 2)
    let cornerRadius = bodyRect.width * 0.225
    let squircle = NSBezierPath(roundedRect: bodyRect, xRadius: cornerRadius, yRadius: cornerRadius)

    // Subtle drop shadow
    cg.saveGState()
    cg.setShadow(
        offset: CGSize(width: 0, height: -s * 0.018),
        blur: s * 0.035,
        color: NSColor(calibratedWhite: 0, alpha: 0.28).cgColor
    )
    NSColor(calibratedRed: 0.14, green: 0.44, blue: 0.88, alpha: 1.0).setFill()
    squircle.fill()
    cg.restoreGState()

    // Gradient background (macOS native cool blue-indigo)
    cg.saveGState()
    squircle.addClip()
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    let gradColors = [
        CGColor(red: 0.22, green: 0.58, blue: 0.98, alpha: 1.0),
        CGColor(red: 0.11, green: 0.34, blue: 0.78, alpha: 1.0),
    ] as CFArray
    if let gradient = CGGradient(colorsSpace: colorSpace, colors: gradColors, locations: [0.0, 1.0]) {
        cg.drawLinearGradient(
            gradient,
            start: CGPoint(x: s * 0.5, y: bodyRect.maxY),
            end: CGPoint(x: s * 0.5, y: bodyRect.minY),
            options: []
        )
    }

    // Inner subtle top rim highlight
    let rimPath = NSBezierPath(roundedRect: bodyRect.insetBy(dx: s * 0.004, dy: s * 0.004), xRadius: cornerRadius, yRadius: cornerRadius)
    rimPath.lineWidth = max(1.0, s * 0.008)
    NSColor(calibratedWhite: 1.0, alpha: 0.22).setStroke()
    rimPath.stroke()

    // Frosted inner document card
    let cardMarginX = bodyRect.width * 0.14
    let cardMarginY = bodyRect.height * 0.17
    let cardRect = CGRect(
        x: bodyRect.minX + cardMarginX,
        y: bodyRect.minY + cardMarginY,
        width: bodyRect.width - cardMarginX * 2,
        height: bodyRect.height - cardMarginY * 2
    )
    let cardRadius = cardRect.width * 0.13
    let cardPath = NSBezierPath(roundedRect: cardRect, xRadius: cardRadius, yRadius: cardRadius)
    NSColor(calibratedWhite: 1.0, alpha: 0.95).setFill()
    cardPath.fill()

    // Draw 3 timeline + subtitle rows centered vertically inside the card
    let rowCount = 3
    let barHeight = cardRect.height * 0.105
    let rowGap = cardRect.height * 0.135
    let totalBlockHeight = CGFloat(rowCount) * barHeight + CGFloat(rowCount - 1) * rowGap
    let firstRowY = cardRect.midY + totalBlockHeight * 0.5 - barHeight
    let leftPad = cardRect.minX + cardRect.width * 0.115
    let timeWidth = cardRect.width * 0.19
    let gap = cardRect.width * 0.065
    let textWidths: [CGFloat] = [0.51, 0.41, 0.47]

    for idx in 0..<rowCount {
        let y = firstRowY - CGFloat(idx) * (barHeight + rowGap)
        let pillRadius = barHeight * 0.5

        // Left timestamp pill (cool muted blue)
        let timeRect = CGRect(x: leftPad, y: y, width: timeWidth, height: barHeight)
        let timePill = NSBezierPath(roundedRect: timeRect, xRadius: pillRadius, yRadius: pillRadius)
        NSColor(calibratedRed: 0.18, green: 0.47, blue: 0.89, alpha: 0.35).setFill()
        timePill.fill()

        // Right subtitle dialogue pill (deep slate)
        let textRect = CGRect(
            x: leftPad + timeWidth + gap,
            y: y,
            width: cardRect.width * textWidths[idx],
            height: barHeight
        )
        let textPill = NSBezierPath(roundedRect: textRect, xRadius: pillRadius, yRadius: pillRadius)
        NSColor(calibratedRed: 0.13, green: 0.23, blue: 0.42, alpha: idx == 1 ? 0.55 : 0.85).setFill()
        textPill.fill()
    }

    cg.restoreGState()
    return bitmap.representation(using: .png, properties: [.compressionFactor: 1.0])
}

let specs: [(name: String, pixels: Int)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
]

for spec in specs {
    if let pngData = drawIcon(pixelSize: spec.pixels) {
        let fileURL = URL(fileURLWithPath: iconsetPath).appendingPathComponent(spec.name)
        try pngData.write(to: fileURL)
    }
}

let proc = Process()
proc.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
proc.arguments = ["-c", "icns", iconsetPath, "-o", icnsPath]
try proc.run()
proc.waitUntilExit()
guard proc.terminationStatus == 0 else {
    fputs("iconutil failed\n", stderr)
    exit(1)
}

// Keep one preview PNG if requested via env, then remove iconset
if let previewOut = ProcessInfo.processInfo.environment["ICON_PREVIEW_PNG"] {
    try? fm.copyItem(
        atPath: (iconsetPath as NSString).appendingPathComponent("icon_256x256@2x.png"),
        toPath: previewOut
    )
}
try? fm.removeItem(atPath: iconsetPath)
