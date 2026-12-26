import SwiftUI

// The preview is drawn from paths. No thumbnails or desktop images are read.
enum Landscape {
  static func draw(_ context: GraphicsContext, in rect: CGRect) {
    var ctx = context
    ctx.clip(to: Path(rect))
    ctx.translateBy(x: rect.minX, y: rect.minY)
    let w = rect.width
    let h = rect.height
    func p(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x * w, y: y * h) }
    func color(_ n: Int) -> Color {
      Color(
        red: Double(n >> 16) / 255, green: Double(n >> 8 & 255) / 255, blue: Double(n & 255) / 255)
    }
    func shade(_ colors: [Int], _ from: CGPoint, _ to: CGPoint) -> GraphicsContext.Shading {
      .linearGradient(.init(colors: colors.map(color)), startPoint: from, endPoint: to)
    }
    let bounds = CGRect(origin: .zero, size: rect.size)
    ctx.fill(
      Path(bounds), with: shade([0x6660BF, 0xB69BE7, 0xFFC8BC, 0xFFAA83], p(0, 0), p(0, 0.64)))
    let sun = p(0.68, 0.4)
    let radius = min(h * 0.123, w * 0.10)
    ctx.fill(
      Path(bounds),
      with: .radialGradient(
        .init(colors: [.white.opacity(0.44), .white.opacity(0)]), center: sun, startRadius: radius,
        endRadius: radius * 3.3))
    ctx.fill(
      Path(
        ellipseIn: CGRect(
          x: sun.x - radius, y: sun.y - radius, width: 2 * radius, height: 2 * radius)),
      with: .color(color(0xFFF6D1)))
    ctx.fill(
      Path(CGRect(x: 0, y: h * 0.59, width: w, height: h * 0.41)),
      with: shade([0xFFCCBD, 0x9A7BD4, 0x594D9F], p(0, 0.59), p(0, 1)))
    for i in 0..<19 {
      let x = w * 0.68 + 5 * sin(Double(i) * 11.1)
      let length = (1 - Double(i) / 24) * (23 + 10 * cos(Double(i) * 4))
      ctx.fill(
        Path(
          CGRect(
            x: x - length / 2, y: 0.595 * h + Double(i) * h * 0.011, width: length, height: 0.75)),
        with: .color(.white.opacity(0.55)))
    }
    func cliff(_ coordinates: [(Double, Double)], _ colors: [Int], _ flip: Bool = false) {
      let pts = coordinates.map { p(flip ? 1 - $0.0 : $0.0, $0.1) }
      var path = Path()
      path.move(to: pts[0])
      for i in 1..<pts.count {
        let a = pts[i - 1]
        let b = pts[i]
        path.addCurve(
          to: b, control1: CGPoint(x: a.x + (b.x - a.x) * 0.36, y: a.y),
          control2: CGPoint(x: b.x - (b.x - a.x) * 0.31, y: b.y))
      }
      path.addLine(to: CGPoint(x: pts[0].x, y: pts[pts.count - 1].y))
      path.closeSubpath()
      ctx.fill(path, with: shade(colors, pts[0], pts.last!))
    }
    cliff(
      [(0, 0.41), (0.18, 0.45), (0.28, 0.49), (0.34, 0.48), (0.47, 0.56), (0.59, 0.6)],
      [0x8C68B8, 0xDB8FAD])
    cliff(
      [(0, 0.32), (0.09, 0.43), (0.14, 0.52), (0.26, 0.57), (0.32, 0.63)], [0x7556AF, 0xBB739F],
      true)
    cliff(
      [(0, 0.32), (0.1, 0.4), (0.23, 0.57), (0.34, 0.59), (0.44, 0.67), (0.55, 0.72)],
      [0x5745A0, 0x9863B4])
    cliff(
      [(0, 0.48), (0.05, 0.59), (0.18, 0.67), (0.25, 0.77), (0.44, 0.84)], [0x3E337A, 0x6755AA],
      true)
    cliff(
      [(0, 0.53), (0.16, 0.65), (0.29, 0.8), (0.42, 0.83), (0.59, 0.96), (0.76, 1.02)],
      [0x2C275C, 0x4B4193])
    cliff(
      [(0, 0.65), (0.09, 0.76), (0.2, 0.87), (0.43, 0.94), (0.67, 1.04)], [0x25234E, 0x322955], true
    )
    let bar = min(12, h * 0.085)
    ctx.fill(Path(CGRect(x: 0, y: 0, width: w, height: bar)), with: .color(.black.opacity(0.22)))
    for index in 0..<4 {
      ctx.fill(
        Path(
          roundedRect: .init(
            x: 7 + CGFloat(index) * 16, y: bar / 2 - 1, width: index == 0 ? 6 : 11, height: 2.5),
          cornerRadius: 1.2), with: .color(.white.opacity(0.85)))
    }
    for i in 0..<3 {
      ctx.fill(
        Path(
          roundedRect: .init(x: w - 10 - CGFloat(i) * 8, y: bar / 2 - 1.5, width: 4, height: 3),
          cornerRadius: 1.2), with: .color(.white.opacity(0.86)))
    }
    let dock = CGRect(x: w / 2 - 48, y: h - 19, width: 96, height: 15)
    ctx.fill(Path(roundedRect: dock, cornerRadius: 5), with: .color(.white.opacity(0.33)))
    for (i, n) in [0x53BDFF, 0xF4F5FA, 0x7CDB9B, 0xFFB875, 0xECA2CE, 0x78B4FF, 0xC0B0FE, 0xF3FAFF]
      .enumerated()
    {
      ctx.fill(
        Path(
          roundedRect: CGRect(
            x: dock.minX + 5 + Double(i) * 11, y: dock.minY + 3, width: 9, height: 9),
          cornerRadius: 2.6), with: .color(color(n)))
    }
  }
}
