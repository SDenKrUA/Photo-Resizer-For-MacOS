import AppKit

// Draw at each output resolution so the icon stays crisp on Retina displays.
let folder = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

for points in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let pixels = points * scale
        let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
                                      bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
                                      isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
        let context = NSGraphicsContext.current!.cgContext
        context.scaleBy(x: CGFloat(pixels) / 1024, y: CGFloat(pixels) / 1024)
        let tile = NSBezierPath(roundedRect: NSRect(x: 68, y: 68, width: 888, height: 888), xRadius: 198, yRadius: 198)
        NSGradient(starting: NSColor(srgbRed: 0.12, green: 0.73, blue: 0.73, alpha: 1),
                   ending: NSColor(srgbRed: 0.04, green: 0.33, blue: 0.60, alpha: 1))!
            .draw(in: tile, angle: -65)
        NSColor.white.withAlphaComponent(0.22).setFill()
        NSBezierPath(roundedRect: NSRect(x: 220, y: 310, width: 550, height: 440), xRadius: 50, yRadius: 50).fill()
        NSColor.white.withAlphaComponent(0.96).setFill()
        NSBezierPath(roundedRect: NSRect(x: 266, y: 264, width: 550, height: 440), xRadius: 50, yRadius: 50).fill()
        let photo = NSBezierPath(roundedRect: NSRect(x: 297, y: 295, width: 488, height: 378), xRadius: 24, yRadius: 24)
        NSColor(srgbRed: 0.13, green: 0.48, blue: 0.66, alpha: 1).setFill()
        photo.fill()
        context.saveGState()
        photo.addClip()
        let mountains = NSBezierPath()
        mountains.move(to: NSPoint(x: 295, y: 295))
        mountains.line(to: NSPoint(x: 295, y: 378))
        mountains.line(to: NSPoint(x: 443, y: 558))
        mountains.line(to: NSPoint(x: 562, y: 421))
        mountains.line(to: NSPoint(x: 645, y: 503))
        mountains.line(to: NSPoint(x: 788, y: 338))
        mountains.line(to: NSPoint(x: 788, y: 295))
        mountains.close()
        NSColor(srgbRed: 0.60, green: 0.87, blue: 0.83, alpha: 1).setFill()
        mountains.fill()
        NSColor.white.withAlphaComponent(0.9).setFill()
        NSBezierPath(ovalIn: NSRect(x: 655, y: 556, width: 64, height: 64)).fill()
        context.restoreGState()
        NSGraphicsContext.restoreGraphicsState()
        let data = bitmap.representation(using: .png, properties: [:])!
        let suffix = scale == 2 ? "@2x" : ""
        try data.write(to: folder.appendingPathComponent("icon_\(points)x\(points)\(suffix).png"))
    }
}
