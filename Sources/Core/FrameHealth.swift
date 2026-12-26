/// SCStream can legitimately report idle callbacks on a motionless desktop.
/// They confirm liveness, but cannot stand in for a missing first or corrupt frame.
public struct FrameHealth: Sendable {
  public enum Event { case image, idle, malformed }
  private var lastSignal: Double?
  private var firstFault: Double?
  public private(set) var ready = false
  public init() {}
  public mutating func record(_ event: Event, now: Double) {
    lastSignal = now
    switch event {
    case .image:
      ready = true
      firstFault = nil
    case .idle: break
    case .malformed: if firstFault == nil { firstFault = now }
    }
  }
  public func healthy(now: Double) -> Bool {
    guard ready, let lastSignal, now - lastSignal < 12 else { return false }
    if let firstFault, now - firstFault >= 3 { return false }
    return true
  }
}
