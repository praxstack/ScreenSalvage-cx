#if DEBUG
  import AppKit
  import Bridge
  import Core

  // Stand-in for the projection worker. The only inherited resources are the
  // controller's private pipes. This child cannot call createDesktop or capture.
  func fixtureWorker(_ mode: String) -> Never {
    guard controllerIsParent() else { exit(20) }
    var first: UInt8 = 0
    guard read(0, &first, 1) == 1, first == 1 else { exit(20) }
    let wire = Wire(input: 0, output: 1)
    guard wire.send(1), wire.send(2) else { exit(20) }
    // Wait for the controller to read Keep before exercising the exit race.
    while read(0, &first, 1) < 0 && errno == EAGAIN { usleep(10000) }
    switch mode {
    case "eof", "stopAfterEOF": close(1)
    case "signal": raise(SIGKILL)
    case "cleanAfterEOF", "errorAfterEOF":
      close(1)
      // Time the exit from when the controller starts cleanup and closes our input.
      // Starting at our own EOF let a slow Mac pass the controller's 120 ms limit.
      var peer = pollfd(fd: 0, events: Int16(POLLIN), revents: 0)
      while read(0, &first, 1) != 0 { _ = poll(&peer, 1, 1000) }
      usleep(20000)
      exit(mode == "cleanAfterEOF" ? 0 : 34)
    case "clean": exit(0)
    case "error": exit(34)
    case "timeout", "stop": break
    default: exit(20)
    }
    sleep(8)
    exit(99)
  }

  @MainActor func checkLifecycle() async throws -> Never {
    let before = snapshot()
    if DesktopConflict.active {
      // Use the real app inventory but prohibit acquiring any global hotkey.
      let controller = Controller()
      controller.preview()
      precondition(
        !controller.registered && !controller.reviewing
          && controller.message == DesktopConflict.message)
      controller.start()
      precondition(
        !controller.running && !controller.ready && controller.message == DesktopConflict.message)
      print("PASS competing app blocked preview and Start without shortcut or display")
    } else {
      print("SKIP live conflict check: no competing desktop")
    }
    for mode in [
      "eof", "stopAfterEOF", "signal", "clean", "error", "stop", "timeout", "cleanAfterEOF",
      "errorAfterEOF",
    ] {
      let request = Request(
        crop: Crop(), original: [:], panel: 0, pixels: .zero, scale: 1, start: clockNow())
      let session = try Session(request: request, fixture: mode)
      // Don't write a second pulse until this test child is ready to receive it.
      var descriptor = pollfd(
        fd: session.downstream.fileHandleForReading.fileDescriptor, events: Int16(POLLIN),
        revents: 0)
      precondition(poll(&descriptor, 1, 3000) == 1)
      for _ in 0..<50 where !session.verified {
        session.beat()
        try await Task.sleep(for: .milliseconds(10))
      }
      precondition(session.verified, mode)
      if mode == "stop" { session.stop() }
      while session.process.isRunning && clockNow() - request.start < 7 {
        if ["eof", "stopAfterEOF", "timeout", "cleanAfterEOF", "errorAfterEOF"].contains(mode) {
          session.beat()
        }
        try await Task.sleep(for: .milliseconds(40))
      }
      if mode == "stopAfterEOF" { session.stop() }
      precondition(!session.process.isRunning, mode)
      let retry = ["eof", "signal", "timeout"].contains(mode)
      precondition(session.interrupted == retry, mode)
      precondition(!session.shouldRetry(afterRollback: false))
      precondition(session.shouldRetry(afterRollback: true) == retry)
      if mode.hasSuffix("AfterEOF") { precondition(session.stopping) }
      print("PASS", mode, "verified", session.verified, "interrupted", session.interrupted)
    }
    precondition(before == snapshot())
    print("PASS unchanged display snapshot")
    exit(0)
  }
#endif
