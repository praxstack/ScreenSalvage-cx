import AppKit
import Bridge
import Core

let arguments = CommandLine.arguments
let app = NSApplication.shared
app.setActivationPolicy(.accessory)
#if DEBUG
  if arguments.contains("--check-editor") { checkEditor() }
#endif
if arguments.count == 3 && ["--session", "--dry-child"].contains(arguments[1]) {
  guard controllerIsParent(), let data = Data(base64Encoded: arguments[2]),
    let request = try? JSONDecoder().decode(Request.self, from: data)
  else { exit(20) }
  let trial = Trial(request)
  trial.start(dry: arguments[1] == "--dry-child")
  withExtendedLifetime(trial) { app.run() }
} else if arguments.contains("--probe") {
  guard let s = NSScreen.panel, s.supported, let area = s.geometry.region(Crop()),
    let before = snapshot(),
    hasDisplayAPI(), registerStop({})
  else { exit(10) }
  print(
    "Display API and shortcut registration available. Capture preflight",
    CGPreflightScreenCaptureAccess())
  let request = Request(
    crop: Crop(), original: before, panel: s.number, pixels: area, scale: 1.25, start: clockNow())
  let session = try Session(request: request, probe: true)
  Task { @MainActor in
    while session.process.isRunning && clockNow() - request.start < 33 {
      session.beat()
      try? await Task.sleep(for: .milliseconds(200))
    }
    let elapsed = clockNow() - request.start
    guard !session.process.isRunning else {
      session.stop()
      exit(12)
    }
    print("Dry trial duration", elapsed, "status", session.process.terminationStatus)
    print("Baseline", before)
    print("Final", snapshot() as Any)
    exit(elapsed >= 29.9 && elapsed < 32 && snapshot() == before ? 0 : 11)
  }
  app.run()
} else {
  app.delegate = Controller.shared
  app.run()
}
