import AppKit
import Bridge
import Core

let CXHome = URL.applicationSupportDirectory.appending(
  path: "ScreenSalvage CX", directoryHint: .isDirectory)

private func bootID() throws -> String {
  var buffer = [CChar](repeating: 0, count: 64)
  var size = buffer.count
  guard sysctlbyname("kern.bootsessionuuid", &buffer, &size, nil, 0) == 0 else {
    throw CocoaError(.fileReadUnknown)
  }
  return String(decoding: buffer.prefix(while: { $0 != 0 }).map(UInt8.init), as: UTF8.self)
}

// The watchdog has no PID parameter. It can only supervise its own parent,
// and only while the executable path and both private pipes still match.
func watch(smoke: Bool) -> Never {
  let parent = getppid()
  guard controllerIsParent(), fcntl(0, F_SETFL, O_NONBLOCK) == 0 else { exit(20) }
  var last = clockNow()
  var buffer = [UInt8](repeating: 0, count: 256)
  while getppid() == parent {
    let n = read(0, &buffer, buffer.count)
    if n == 0 { exit(0) }
    if n > 0 { last = clockNow() } else if errno != EAGAIN && errno != EINTR { exit(20) }
    if clockNow() - last > (smoke ? 6 : 20) {
      if controllerIsParent(), getppid() == parent { kill(parent, SIGKILL) }
      exit(0)
    }
    Thread.sleep(forTimeInterval: 0.5)
  }
  exit(0)
}

@MainActor final class Supervisor {
  static let shared = Supervisor()
  let managed = CommandLine.arguments.dropFirst().first == "--cx-managed"
  private(set) var notice: String?
  private(set) var unavailable = false

  func reportStartupFailure(_ error: Error) {
    unavailable = true
    notice = "Standby only · check CX storage and restart"
    NSLog("CX recovery unavailable: %@", error.localizedDescription)
  }

  private let child = Process()
  private let channel = Pipe()
  private var activity: NSObjectProtocol?
  private var lockFD: Int32 = -1

  func start(smoke: URL? = nil) throws {
    let dir = smoke ?? CXHome
    let fm = FileManager.default
    try fm.createDirectory(
      at: dir, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
    lockFD = open(
      dir.appending(path: "instance.lock").path, O_CREAT | O_RDWR | O_CLOEXEC | O_NOFOLLOW, 0o600)
    guard lockFD >= 0 else { throw CocoaError(.fileWriteUnknown) }
    guard flock(lockFD, LOCK_EX | LOCK_NB) == 0 else { exit(0) }
    guard managed || smoke != nil else { return }
    let stop = dir.appending(path: "force-stop")
    if fm.fileExists(atPath: stop.path) {
      let date = try stop.resourceValues(forKeys: [.contentModificationDateKey])
        .contentModificationDate
      try fm.removeItem(at: stop)
      if let date, abs(date.timeIntervalSinceNow) < 60 { exit(0) }
    }
    let blocked = dir.appending(path: "blocked")
    switch try LaunchHistory.admit(in: dir, boot: bootID(), now: clockNow()) {
    case .normal: break
    case .repaired:
      notice = "Launch history repaired · resume off"
      NSLog("CX repaired launch history and disabled automatic resume")
    case .blocked:
      try Data("Too many starts in two minutes".utf8).write(to: blocked, options: .atomic)
      exit(0)
    }
    try? fm.removeItem(at: blocked)
    signal(SIGPIPE, SIG_IGN)
    child.executableURL = Bundle.main.executableURL
    child.standardInput = channel
    child.standardOutput = Pipe()
    child.arguments = [smoke == nil ? "--cx-watch" : "--cx-watch-smoke"]
    try child.run()
    let fd = channel.fileHandleForWriting.fileDescriptor
    guard fcntl(fd, F_SETFL, O_NONBLOCK) == 0 else { exit(75) }
    activity = ProcessInfo.processInfo.beginActivity(
      options: .userInitiatedAllowingIdleSystemSleep,
      reason: "Monitor ScreenSalvage CX responsiveness")
    Task { @MainActor in
      var ready = false
      while true {
        var beat: UInt8 = 1
        guard self.child.isRunning, write(fd, &beat, 1) == 1 else { exit(75) }
        if let smoke {
          if !ready {
            do {
              try Data(String(getpid()).utf8).write(
                to: smoke.appending(path: "ready"), options: .atomic)
            } catch { exit(74) }
            ready = true
          }
          if fm.fileExists(atPath: smoke.appending(path: "quit").path) { exit(0) }
        }
        try? await Task.sleep(for: .seconds(1))
      }
    }
  }
}
