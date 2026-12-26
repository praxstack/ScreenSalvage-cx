import CoreGraphics

extension Crop {
  public var raw: CGRect {
    CGRect(x: left, y: top, width: 2880 - left - right, height: 1864 - top - bottom)
  }
  public func dragged(start: CGPoint, end: CGPoint, tolerance: CGFloat) -> Crop {
    var result = self
    let r = raw
    let west = abs(start.x - r.minX) < tolerance
    let east = abs(start.x - r.maxX) < tolerance
    let north = abs(start.y - r.minY) < tolerance
    let south = abs(start.y - r.maxY) < tolerance
    let delta = CGPoint(x: end.x - start.x, y: end.y - start.y)
    var a = r.minX
    var b = r.maxX
    var c = r.minY
    var d = r.maxY
    if r.insetBy(dx: -tolerance, dy: -tolerance).contains(start) && (west || east || north || south)
    {
      if west { a = min(b - 200, a + delta.x) }
      if east { b = max(a + 200, b + delta.x) }
      if north { c = min(d - 160, c + delta.y) }
      if south { d = max(c + 160, d + delta.y) }
    } else if r.contains(start) {
      a = max(0, min(2880 - r.width, a + delta.x))
      b = a + r.width
      c = max(0, min(1864 - r.height, c + delta.y))
      d = c + r.height
    } else {
      a = min(start.x, end.x)
      b = max(start.x, end.x)
      c = min(start.y, end.y)
      d = max(start.y, end.y)
      if b - a < 200 || d - c < 160 { return self }
    }
    result.left = Int(max(0, min(2680, a)).rounded())
    result.right = Int(max(0, min(2680, 2880 - b)).rounded())
    result.top = Int(max(0, min(1704, c)).rounded())
    result.bottom = Int(max(0, min(1704, 1864 - d)).rounded())
    return result
  }
}
