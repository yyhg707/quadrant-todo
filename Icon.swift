import AppKit

let base = URL(fileURLWithPath: CommandLine.arguments[1])
let folder = base.appendingPathComponent("AppIcon.iconset")
try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
let colors: [NSColor] = [
    NSColor(srgbRed: 0.43, green: 0.49, blue: 0.54, alpha: 1),
    NSColor(srgbRed: 0.69, green: 0.49, blue: 0.22, alpha: 1),
    NSColor(srgbRed: 0.27, green: 0.46, blue: 0.81, alpha: 1),
    NSColor(srgbRed: 0.83, green: 0.36, blue: 0.35, alpha: 1)
]
for size in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let pixels = size * scale
        let image = NSImage(size: NSSize(width: pixels, height: pixels))
        image.lockFocus()
        let p = CGFloat(pixels)
        NSColor(srgbRed: 0.96, green: 0.95, blue: 0.93, alpha: 1).setFill()
        NSBezierPath(roundedRect: NSRect(x: p * 0.06, y: p * 0.06, width: p * 0.88, height: p * 0.88), xRadius: p * 0.20, yRadius: p * 0.20).fill()
        for i in 0..<4 {
            let x = p * (i % 2 == 0 ? 0.17 : 0.52)
            let y = p * (i < 2 ? 0.17 : 0.52)
            colors[i].setFill()
            NSBezierPath(roundedRect: NSRect(x: x, y: y, width: p * 0.31, height: p * 0.31), xRadius: p * 0.055, yRadius: p * 0.055).fill()
            NSColor.white.setStroke()
            let check = NSBezierPath()
            check.lineWidth = p * 0.026
            check.lineCapStyle = .round
            check.lineJoinStyle = .round
            check.move(to: NSPoint(x: x + p * 0.075, y: y + p * 0.15))
            check.line(to: NSPoint(x: x + p * 0.135, y: y + p * 0.095))
            check.line(to: NSPoint(x: x + p * 0.235, y: y + p * 0.215))
            check.stroke()
        }
        image.unlockFocus()
        let bitmap = NSBitmapImageRep(data: image.tiffRepresentation!)!
        let data = bitmap.representation(using: .png, properties: [:])!
        let suffix = scale == 2 ? "@2x" : ""
        try data.write(to: folder.appendingPathComponent("icon_\(size)x\(size)\(suffix).png"))
    }
}
