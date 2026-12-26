import Foundation

/// Boot-relative time prevents clock corrections from defeating the crash budget.
public struct LaunchBudget: Codable {
  private var boot = ""
  private var starts: [Double] = []
  public init() {}
  public mutating func admit(boot: String, now: Double) -> Bool {
    guard !boot.isEmpty, now.isFinite, now >= 0 else { return false }
    if boot != self.boot {
      starts = []
      self.boot = boot
    }
    guard starts.allSatisfy({ $0 <= now }) else { return false }
    starts.removeAll { now - $0 >= 120 }
    guard starts.count < 3 else { return false }
    starts.append(now)
    return true
  }
}

/// Separate reasons can overlap during lid close, screen lock and user switching.
public struct Recovery {
  public enum Block: Hashable { case system, display, user, lock }
  public enum Step { case waiting, check, expired }
  private var blocks = Set<Block>()
  private var deadline: Double?
  private var attempts = 0
  public var pending: Bool { deadline != nil }
  public var awake: Bool { blocks.isEmpty }
  public init() {}
  public mutating func schedule(_ now: Double) {
    guard !pending else { return }
    attempts = 0
    deadline = now + 5
  }
  public mutating func suspend(_ reason: Block) { blocks.insert(reason) }
  public mutating func wake(_ reason: Block, now: Double) {
    guard blocks.remove(reason) != nil, awake, pending else { return }
    attempts = 0
    deadline = now + 5
  }
  public mutating func cancel() { deadline = nil }
  public mutating func step(_ now: Double) -> Step {
    guard awake, let deadline, now >= deadline else { return .waiting }
    let delays = [2.0, 4, 8, 16, 30]
    guard attempts < delays.count else {
      cancel()
      return .expired
    }
    self.deadline = now + delays[attempts]
    attempts += 1
    return .check
  }
}
