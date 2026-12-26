import AppKit
import Bridge
import Core

@MainActor final class Session {
  let process = Process()
  let upstream = Pipe(), downstream = Pipe()
  let request: Request
  private var lease: Lease
  private let wire: Wire
  var verified: Bool { lease.kept }
  var stopping = false
  init(request: Request, probe: Bool = false) throws {
    self.request = request
    self.lease = Lease(now: request.start)
    wire = Wire(
      input: downstream.fileHandleForReading.fileDescriptor,
      output: upstream.fileHandleForWriting.fileDescriptor)
    process.executableURL = Bundle.main.executableURL
    process.standardInput = upstream
    process.standardOutput = downstream
    process.arguments = [
      probe ? "--dry-child" : "--session", try JSONEncoder().encode(request).base64EncodedString(),
    ]
    // Queue the start byte before spawning. The child reads a nonblocking pipe.
    guard wire.send(1) else { throw CocoaError(.fileWriteUnknown) }
    try process.run()
    // Process normally closes these for Pipe. Also close any retained ends.
    try? upstream.fileHandleForReading.close()
    try? downstream.fileHandleForWriting.close()
  }
  func beat() {
    guard !stopping else { return }
    if !wire.poll(&lease, now: clockNow(), allowKeep: true) || !wire.send(1) { stop() }
  }
  func stop() {
    guard !stopping else { return }
    stopping = true
    try? upstream.fileHandleForWriting.close()
    if process.isRunning { process.terminate() }
    Task { [process] in
      try? await Task.sleep(for: .milliseconds(700))
      if process.isRunning { kill(process.processIdentifier, SIGKILL) }
    }
  }
}
