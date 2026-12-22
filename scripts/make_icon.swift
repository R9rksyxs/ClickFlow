import AppKit

let output = URL(fileURLWithPath: CommandLine.arguments[1])
try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)

func render(_ pixels: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
                               bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let s = CGFloat(pixels) / 1024
    func rect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> NSRect {
        NSRect(x: x * s, y: y * s, width: w * s, height: h * s)
    }
    func rounded(_ r: NSRect, _ radius: CGFloat) -> NSBezierPath {
        NSBezierPath(roundedRect: r, xRadius: radius * s, yRadius: radius * s)
    }
    let background = rounded(rect(100, 100, 824, 824), 185)
    NSGradient(starting: NSColor(red: 0.36, green: 0.24, blue: 0.95, alpha: 1),
               ending: NSColor(red: 0.02, green: 0.72, blue: 0.86, alpha: 1))!
        .draw(in: background, angle: 60)
    // Mouse body, wheel and side buttons
    NSColor.white.setFill()
    rounded(rect(340, 230, 344, 564), 172).fill()
    NSColor(red: 0.22, green: 0.30, blue: 0.85, alpha: 1).setFill()
    rounded(rect(488, 612, 48, 118), 24).fill()
    NSColor(white: 1, alpha: 0.95).setFill()
    rounded(rect(280, 522, 42, 108), 21).fill()
    rounded(rect(280, 392, 42, 108), 21).fill()
    // Motion trails
    NSColor(white: 1, alpha: 0.55).setFill()
    rounded(rect(736, 560, 100, 36), 18).fill()
    rounded(rect(736, 488, 136, 36), 18).fill()
    rounded(rect(736, 416, 100, 36), 18).fill()
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

for size in [16, 32, 128, 256, 512] {
    try render(size).write(to: output.appendingPathComponent("icon_\(size)x\(size).png"))
    try render(size * 2).write(to: output.appendingPathComponent("icon_\(size)x\(size)@2x.png"))
}
