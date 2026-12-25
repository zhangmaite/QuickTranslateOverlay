import AppKit

let folder = URL(fileURLWithPath: CommandLine.arguments[1])
for size in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let pixels = size * scale
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8,
            samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        let transform = NSAffineTransform()
        transform.scale(by: CGFloat(pixels) / 1024)
        transform.concat()
        let base = NSBezierPath(roundedRect: NSRect(x: 88, y: 88, width: 848, height: 848), xRadius: 190, yRadius: 190)
        let navy = NSColor(srgbRed: 0.08, green: 0.20, blue: 0.50, alpha: 1)
        let teal = NSColor(srgbRed: 0.03, green: 0.66, blue: 0.67, alpha: 1)
        NSGradient(starting: navy, ending: teal)!.draw(in: base, angle: 54)
        let bubble = NSBezierPath(roundedRect: NSRect(x: 183, y: 343, width: 655, height: 430), xRadius: 100, yRadius: 100)
        NSColor.white.setFill()
        bubble.fill()
        let tail = NSBezierPath()
        tail.move(to: NSPoint(x: 317, y: 360))
        tail.line(to: NSPoint(x: 317, y: 215))
        tail.line(to: NSPoint(x: 502, y: 360))
        tail.close()
        tail.fill()
        let string = NSAttributedString(string: "文A", attributes: [.font: NSFont.systemFont(ofSize: 270, weight: .bold), .foregroundColor: navy])
        let sz = string.size()
        string.draw(at: NSPoint(x: 512 - sz.width / 2, y: 560 - sz.height / 2))
        NSGraphicsContext.restoreGraphicsState()
        let suffix = scale == 1 ? "" : "@2x"
        try rep.representation(using: .png, properties: [:])!.write(to: folder.appendingPathComponent("icon_\(size)x\(size)\(suffix).png"))
    }
}
