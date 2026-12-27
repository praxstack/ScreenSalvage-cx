import AppKit
import Bridge
import Core

let arguments = CommandLine.arguments
if arguments.count == 2 && ["--cx-watch", "--cx-watch-smoke"].contains(arguments[1]) {
  watch(smoke: arguments[1] == "--cx-watch-smoke")
}
if arguments.count == 3 && arguments[1] == "--cx-smoke" {
  let dir = URL(fileURLWithPath: arguments[2]).resolvingSymlinksInPath()
  guard arguments[2].hasPrefix("/"),
    dir.path.hasPrefix(URL.temporaryDirectory.resolvingSymlinksInPath().path + "/")
      || dir.path.hasPrefix("/private/tmp/")
  else { exit(64) }
  try Supervisor.shared.start(smoke: dir)
  RunLoop.main.run()
  exit(0)
}
#if DEBUG
  if arguments.count == 3 && arguments[1] == "--fixture-worker" { fixtureWorker(arguments[2]) }
  if arguments.contains("--check-lifecycle") {
    Task { @MainActor in
      do { try await checkLifecycle() } catch {
        print(error)
        exit(55)
      }
    }
    RunLoop.main.run()
    exit(55)
  }
#endif
let app = NSApplication.shared
app.setActivationPolicy(.accessory)
#if DEBUG
  if arguments.contains("--check-recovery") { try checkRecovery() }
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
  guard !DesktopConflict.active, let s = NSScreen.panel, s.supported,
    let area = s.geometry.region(Crop()),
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
  do { try Supervisor.shared.start() } catch {
    Supervisor.shared.reportStartupFailure(error)
  }
  app.delegate = Controller.shared
  app.run()
}
