import Darwin
import Foundation

// All control messages fit into one atomic pipe write. Never let a wedged peer
// block the local watchdog. A full, broken, or closed pipe ends the trial.
public struct Wire {
  let input: Int32
  let output: Int32
  public init(input: Int32, output: Int32) {
    self.input = input
    self.output = output
    signal(SIGPIPE, SIG_IGN)
    for fd in [input, output] {
      guard fcntl(fd, F_SETFL, fcntl(fd, F_GETFL) | O_NONBLOCK) == 0 else { exit(20) }
    }
  }
  public func send(_ byte: UInt8) -> Bool {
    var b = byte
    return write(output, &b, 1) == 1
  }
  public func poll(_ lease: inout Lease, now: Double, allowKeep: Bool) -> Bool {
    guard lease.accept(.tick, now: now) else { return false }
    var bytes = [UInt8](repeating: 0, count: 32)
    let n = read(input, &bytes, 32)
    if n < 0 { return errno == EAGAIN || errno == EINTR }
    guard n > 0 else { return false }
    for b in bytes.prefix(n) {
      switch b {
      case 1: guard lease.accept(.pulse, now: now) else { return false }
      case 2 where allowKeep: guard lease.accept(.keep, now: now) else { return false }
      default: return false
      }
    }
    return true
  }
}
