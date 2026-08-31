import AppKit
import Foundation

struct IconRenderer {
    let size: CGFloat

    func image() -> NSImage {
        let image = NSImage(size: NSSize(width: size, height: size))
        image.lockFocus()
        defer { image.unlockFocus() }

        NSColor.clear.setFill()
        NSRect(x: 0, y: 0, width: size, height: size).fill()

        drawBase()
        drawInnerGlass()
        drawGrid()

        return image
    }

    private func drawBase() {
        let rect = NSRect(x: size * 0.055, y: size * 0.055, width: size * 0.89, height: size * 0.89)
        let radius = size * 0.205
        let path = NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)

        let gradient = NSGradient(colors: [
            NSColor(calibratedRed: 0.97, green: 0.98, blue: 1.00, alpha: 1.0),
            NSColor(calibratedRed: 0.80, green: 0.84, blue: 0.90, alpha: 1.0),
            NSColor(calibratedRed: 0.58, green: 0.63, blue: 0.71, alpha: 1.0),
            NSColor(calibratedRed: 0.34, green: 0.38, blue: 0.45, alpha: 1.0)
        ])
        gradient?.draw(in: path, angle: 92)

        NSColor.white.withAlphaComponent(0.18).setStroke()
        path.lineWidth = size * 0.006
        path.stroke()
    }

    private func drawInnerGlass() {
        let rect = NSRect(x: size * 0.115, y: size * 0.12, width: size * 0.77, height: size * 0.76)
        let radius = size * 0.145
        let path = NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)

        let gradient = NSGradient(colors: [
            NSColor.white.withAlphaComponent(0.58),
            NSColor.white.withAlphaComponent(0.18),
            NSColor.black.withAlphaComponent(0.05)
        ])
        gradient?.draw(in: path, angle: 100)

        NSColor.white.withAlphaComponent(0.32).setStroke()
        path.lineWidth = size * 0.0045
        path.stroke()

        let softTop = NSBezierPath(roundedRect: rect.insetBy(dx: size * 0.032, dy: size * 0.040), xRadius: radius * 0.84, yRadius: radius * 0.84)
        NSColor.white.withAlphaComponent(0.08).setFill()
        softTop.fill()
    }

    private func drawGrid() {
        let tileSize = size * 0.158
        let gap = size * 0.046
        let total = tileSize * 3 + gap * 2
        let startX = (size - total) / 2
        let startY = (size - total) / 2
        let neutralTile = NSColor(calibratedWhite: 0.96, alpha: 0.82)
        let mutedTile = NSColor(calibratedWhite: 0.88, alpha: 0.74)
        let accentTile = NSColor(calibratedRed: 0.18, green: 0.48, blue: 0.96, alpha: 0.82)

        for row in 0..<3 {
            for column in 0..<3 {
                let index = row * 3 + column
                let x = startX + CGFloat(column) * (tileSize + gap)
                let y = startY + CGFloat(2 - row) * (tileSize + gap)
                let rect = NSRect(x: x, y: y, width: tileSize, height: tileSize)
                let isCenter = index == 4
                let color = isCenter ? accentTile : (index.isMultiple(of: 2) ? neutralTile : mutedTile)
                drawTile(in: rect, color: color, emphasized: isCenter)
            }
        }
    }

    private func drawTile(in rect: NSRect, color: NSColor, emphasized: Bool) {
        let radius = rect.width * 0.27
        let path = NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)

        let gradient = NSGradient(colors: [
            NSColor.white.withAlphaComponent(emphasized ? 0.90 : 0.74),
            color,
            NSColor.black.withAlphaComponent(emphasized ? 0.03 : 0.06)
        ])
        gradient?.draw(in: path, angle: 95)

        NSColor.white.withAlphaComponent(emphasized ? 0.64 : 0.42).setStroke()
        path.lineWidth = size * 0.004
        path.stroke()

        let shineRect = rect.insetBy(dx: rect.width * 0.16, dy: rect.height * 0.13)
        let shine = NSBezierPath(roundedRect: NSRect(
            x: shineRect.minX,
            y: shineRect.maxY - shineRect.height * 0.36,
            width: shineRect.width,
            height: shineRect.height * 0.30
        ), xRadius: shineRect.width * 0.13, yRadius: shineRect.width * 0.13)
        NSColor.white.withAlphaComponent(emphasized ? 0.36 : 0.22).setFill()
        shine.fill()
    }

}

func pngData(from image: NSImage, pixels: Int) -> Data? {
    let outputSize = NSSize(width: pixels, height: pixels)
    guard let bitmap = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: pixels,
        pixelsHigh: pixels,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ) else {
        return nil
    }

    bitmap.size = outputSize
    let previousContext = NSGraphicsContext.current
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
    image.draw(in: NSRect(origin: .zero, size: outputSize), from: .zero, operation: .copy, fraction: 1)
    NSGraphicsContext.current = previousContext
    return bitmap.representation(using: .png, properties: [:])
}

let scriptURL = URL(fileURLWithPath: CommandLine.arguments[0])
let rootURL = scriptURL
    .deletingLastPathComponent()
    .deletingLastPathComponent()
let packagingURL = rootURL.appendingPathComponent("Packaging", isDirectory: true)
let iconsetURL = packagingURL.appendingPathComponent("AppIcon.iconset", isDirectory: true)
let previewURL = packagingURL.appendingPathComponent("AppIcon-1024.png")

let fileManager = FileManager.default
if fileManager.fileExists(atPath: iconsetURL.path) {
    try fileManager.removeItem(at: iconsetURL)
}
try fileManager.createDirectory(at: iconsetURL, withIntermediateDirectories: true)

let baseImage = IconRenderer(size: 1024).image()
let iconFiles: [(String, Int)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024)
]

for (filename, pixels) in iconFiles {
    guard let data = pngData(from: baseImage, pixels: pixels) else {
        fatalError("Could not render \(filename)")
    }
    try data.write(to: iconsetURL.appendingPathComponent(filename), options: [.atomic])
}

guard let previewData = pngData(from: baseImage, pixels: 1024) else {
    fatalError("Could not render preview image")
}
try previewData.write(to: previewURL, options: [.atomic])
