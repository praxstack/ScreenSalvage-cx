import AppKit

// Draw local, resolution-specific application icons at build time.
func box(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat) -> NSBezierPath {
  NSBezierPath(roundedRect: .init(x: x, y: y, width: w, height: h), xRadius: r, yRadius: r)
}
let destination = URL(fileURLWithPath: CommandLine.arguments[1])
let stop = CommandLine.arguments.contains("--stop")
for n in [16, 32, 128, 256, 512] {
  for scale in 1...2 {
    let size = n * scale
    guard
      let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8,
        samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
        bytesPerRow: 0, bitsPerPixel: 0),
      let ctx = NSGraphicsContext(bitmapImageRep: rep)
    else { exit(1) }
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = ctx
    ctx.cgContext.scaleBy(x: CGFloat(size) / 1024, y: CGFloat(size) / 1024)
    let tile = box(87, 87, 850, 850, 196)
    let start = stop ? NSColor.systemRed : NSColor(srgbRed: 0.10, green: 0.26, blue: 0.39, alpha: 1)
    let end =
      stop
      ? NSColor(srgbRed: 0.65, green: 0.04, blue: 0.13, alpha: 1)
      : NSColor(srgbRed: 0.025, green: 0.08, blue: 0.17, alpha: 1)
    NSGradient(starting: start, ending: end)?.draw(in: tile, angle: -75)
    NSColor.white.set()
    if stop {
      box(304, 304, 416, 416, 66).fill()
    } else {
      let frame = box(194, 277, 636, 470, 62)
      frame.lineWidth = 38
      frame.stroke()
      NSGradient(starting: .systemMint, ending: .systemTeal)?.draw(
        in: box(356, 432, 413, 254, 26), angle: -45)
      let mark = NSBezierPath()
      mark.move(to: NSPoint(x: 305, y: 557))
      mark.line(to: NSPoint(x: 305, y: 382))
      mark.line(to: NSPoint(x: 480, y: 382))
      mark.lineWidth = 34
      mark.lineCapStyle = .round
      mark.lineJoinStyle = .round
      mark.stroke()
    }
    NSGraphicsContext.restoreGraphicsState()
    let name = "icon_\(n)x\(n)" + (scale == 2 ? "@2x" : "") + ".png"
    try rep.representation(using: .png, properties: [:])?.write(
      to: destination.appending(path: name))
  }
}
