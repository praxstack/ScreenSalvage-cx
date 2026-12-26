import CoreGraphics

/// Reserve a small shared edge on the outermost left display. Never insert
/// a virtual desktop between existing displays, even with negative origins.
public enum Placement {
  public static func extensionFrame(around screens: [CGRect], size: CGSize) -> CGRect? {
    guard size.width >= 8, size.height >= 8,
      screens.allSatisfy({ !$0.isEmpty }),
      let edge = screens.min(by: {
        $0.minX == $1.minX ? $0.minY < $1.minY : $0.minX < $1.minX
      })
    else { return nil }
    return CGRect(
      x: edge.minX - size.width, y: edge.minY + 8 - size.height,
      width: size.width, height: size.height)
  }
}
