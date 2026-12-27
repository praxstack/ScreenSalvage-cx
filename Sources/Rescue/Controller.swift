import Bridge
import Core
import SwiftUI

@MainActor @Observable final class Controller: NSObject, NSApplicationDelegate {
  static let shared = Controller()
  var crop = Crop()
  var density = 1.25
  var layout = Layout(frame: CGRect(x: 0, y: 0, width: 1440, height: 932), topInset: 38)
  var reviewing = false
  var tested = false
  var registered = false
  var permission = false
  var message = ""
  var multi = false
  var running = false
  var canSave = false
  var saved: [Profile] = []
  var area: CGRect? { layout.region(crop) }
  var ready: Bool {
    registered && tested && permission && reviewing && approved != nil && area != nil
  }
  @ObservationIgnored private var approved: Snapshot?
  @ObservationIgnored private var window: NSWindow?
  @ObservationIgnored private var outline: NSPanel?
  @ObservationIgnored private var status: NSStatusItem?
  @ObservationIgnored private var session: Session?
  @ObservationIgnored private var last: Profile?
  @ObservationIgnored private var checking = false
  @ObservationIgnored private var quitPending = false
  @ObservationIgnored private var stopItem: NSMenuItem?
  @ObservationIgnored private var saveItem: NSMenuItem?
  @ObservationIgnored private var lockedCrop: Crop?
  @ObservationIgnored private var lockedDensity = 0.0

  @ObservationIgnored private var recovery = Recovery()
  @ObservationIgnored private var resuming: Restore?
  @ObservationIgnored private var verifiedLayout: Restore?
  @ObservationIgnored private var suspending = false
  @ObservationIgnored private var pauseItem: NSMenuItem?
  @ObservationIgnored private var phaseItem: NSMenuItem?
  private var managed: Bool { Supervisor.shared.managed && !Supervisor.shared.unavailable }

  @ObservationIgnored private var releasePending = false
  private func releaseIfIdle() {
    guard
      (registered || releasePending) && !running && !reviewing
        && !(recovery.pending && recovery.awake)
    else { return }
    registered = false
    releasePending = !unregisterStop()
    if releasePending { phaseItem?.title = "Shortcut release failed · quit CX" }
  }

  @discardableResult private func canPrepare() -> Bool {
    if Supervisor.shared.unavailable || DesktopConflict.active {
      recovery.cancel()
      stopItem?.isEnabled = running
      edit()
      message =
        Supervisor.shared.unavailable
        ? "CX storage or supervision unavailable. Check the menu bar and restart CX."
        : DesktopConflict.message
      phaseItem?.title =
        Supervisor.shared.unavailable
        ? (Supervisor.shared.notice ?? "Standby only") : "Other desktop in use"
      return false
    }
    return true
  }

  private func registerShortcut() {
    #if DEBUG
      if CommandLine.arguments.contains("--check-lifecycle") { return }
    #endif
    if !registered {
      registered = registerStop({ MainActor.assumeIsolated { Controller.shared.shortcut() } })
      if registered { releasePending = false }
    }
  }
  func applicationDidFinishLaunching(_ notification: Notification) {
    saved =
      (UserDefaults.standard.data(forKey: "verified.v1").flatMap {
        try? JSONDecoder().decode([Profile].self, from: $0)
      }) ?? []
    status = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    status?.button?.image =
      NSImage(
        systemSymbolName: "rectangle.inset.topright.filled",
        accessibilityDescription: "ScreenSalvage CX")
      ?? NSImage(systemSymbolName: "display", accessibilityDescription: "ScreenSalvage CX")
    let menu = NSMenu()
    phaseItem = menu.addItem(withTitle: "Standby", action: nil, keyEquivalent: "")
    phaseItem?.isEnabled = false
    if let notice = Supervisor.shared.notice { phaseItem?.title = notice }
    menu.addItem(.separator())
    for (name, action) in [
      ("Calibrate…", #selector(show)), ("Stop     ⌃⌥⌘S", #selector(stop)),
      (managed ? "Save verified profile & resume" : "Save verified profile", #selector(save)),
      ("Disable automatic resume", #selector(disarm)), ("Quit ScreenSalvage CX", #selector(quit)),
    ] {
      let item = menu.addItem(withTitle: name, action: action, keyEquivalent: "")
      item.target = self
      if action == #selector(disarm) { pauseItem = item }
      if action == #selector(stop) { stopItem = item }
      if action == #selector(save) { saveItem = item }
    }
    menu.autoenablesItems = false
    stopItem?.isEnabled = false
    saveItem?.isEnabled = false
    status?.menu = menu
    DistributedNotificationCenter.default().addObserver(
      self, selector: #selector(quit), name: .init("org.praxstack.ScreenSalvageCX.rollback"),
      object: nil)
    NotificationCenter.default.addObserver(
      self, selector: #selector(changed), name: NSApplication.didChangeScreenParametersNotification,
      object: nil)
    let workspace = NSWorkspace.shared.notificationCenter
    for event in [
      NSWorkspace.willSleepNotification, NSWorkspace.screensDidSleepNotification,
      NSWorkspace.sessionDidResignActiveNotification, NSWorkspace.didWakeNotification,
      NSWorkspace.screensDidWakeNotification, NSWorkspace.sessionDidBecomeActiveNotification,
    ] {
      workspace.addObserver(self, selector: #selector(power(_:)), name: event, object: nil)
    }
    for name in ["com.apple.screenIsLocked", "com.apple.screenIsUnlocked"] {
      DistributedNotificationCenter.default().addObserver(
        self, selector: #selector(power(_:)),
        name: .init(name), object: nil, suspensionBehavior: .deliverImmediately)
    }
    pauseItem?.isEnabled = Restore.saved != nil
    if Supervisor.shared.unavailable { return }
    if let notice = Supervisor.shared.notice { message = notice }
    if managed {
      let user = Restore.console
      if Restore.locked(user) { recovery.suspend(.lock) }
      if user[kCGSessionOnConsoleKey] as? Bool == false { recovery.suspend(.user) }
      schedule()
    } else {
      show()
    }
    #if DEBUG
      if CommandLine.arguments.contains("--preview-check") {
        Task {
          let before = snapshot()
          let first = window?.frame ?? .zero
          guard !registered, !ready, let area, layout.window(area).contains(first) else { exit(50) }
          preview()
          try? await Task.sleep(for: .milliseconds(550))
          print(
            "Editor", first, "outline", outline?.frame as Any, "eligible", approved != nil, "armed",
            tested)
          guard registered, reviewing, !tested, !ready, approved != nil, outline?.isVisible == true,
            outline?.frame == layout.window(area), snapshot() == before
          else { exit(51) }
          edit()
          guard !registered, !reviewing, outline == nil, !ready, snapshot() == before else {
            exit(52)
          }
          exit(0)
        }
      }
    #endif
    Task {
      while true {
        tick()
        try? await Task.sleep(for: .milliseconds(running ? 220 : 1000))
      }
    }
  }
  func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool
  {
    show()
    return true
  }
  func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
    if session != nil {
      quitPending = true
      session?.stop()
      return .terminateLater
    }
    return .terminateNow
  }
  @objc func quit() {
    disarm()
    NSApp.terminate(nil)
  }
  @objc func disarm() {
    recovery.cancel()
    releaseIfIdle()
    resuming = nil
    stopItem?.isEnabled = running
    do {
      try Restore.clear()
      pauseItem?.isEnabled = false
      phaseItem?.title = running ? "Desktop active" : "Standby"
    } catch {
      phaseItem?.title = "Could not disable resume"
      message = error.localizedDescription
    }
  }
  private func schedule() {
    guard managed, let record = Restore.saved, saved.contains(record.profile),
      !DesktopConflict.active, window?.isVisible != true
    else { return }
    if recovery.awake { registerShortcut() }
    recovery.schedule(clockNow())
    phaseItem?.title = "Checking saved desktop…"
    stopItem?.isEnabled = true
  }
  @objc private func power(_ event: Notification) {
    let block: Recovery.Block
    let asleep: Bool
    switch event.name {
    case NSWorkspace.willSleepNotification: (block, asleep) = (.system, true)
    case NSWorkspace.didWakeNotification: (block, asleep) = (.system, false)
    case NSWorkspace.screensDidSleepNotification: (block, asleep) = (.display, true)
    case NSWorkspace.screensDidWakeNotification: (block, asleep) = (.display, false)
    case NSWorkspace.sessionDidResignActiveNotification: (block, asleep) = (.user, true)
    case NSWorkspace.sessionDidBecomeActiveNotification: (block, asleep) = (.user, false)
    case .init("com.apple.screenIsLocked"): (block, asleep) = (.lock, true)
    default: (block, asleep) = (.lock, false)
    }
    if asleep {
      recovery.suspend(block)
      suspending = running
      session?.stop()
      if reviewing { edit() }
      schedule()
      releaseIfIdle()
    } else {
      recovery.wake(block, now: clockNow())
      if recovery.awake && recovery.pending && canPrepare() { registerShortcut() }
      if !recovery.pending && !running && window?.isVisible != true
        && (block == .user || block == .lock)
      {
        schedule()
      }
    }
  }
  private func attemptRecovery() {
    switch recovery.step(clockNow()) {
    case .waiting: return
    case .expired:
      releaseIfIdle()
      phaseItem?.title = "Resume paused"
      stopItem?.isEnabled = false
      message =
        "Saved desktop paused. Check the connected screens and Screen Recording access before trying again."
    case .check:
      guard let record = Restore.saved, saved.contains(record.profile),
        let request = record.request(profiles: saved)
      else { return }
      registerShortcut()
      guard registered else { return }
      // Consume before launch. A crash, failed frame or missed Keep must not replay.
      do { try Restore.clear() } catch { return }
      recovery.cancel()
      pauseItem?.isEnabled = false
      resuming = record
      crop = request.crop
      density = request.scale
      launch(request)
    }
  }
  @objc func changed() {
    guard !running else { return }
    // WindowServer can announce a refresh with the same geometry.
    if reviewing, let approved, snapshot() == approved, let s = NSScreen.panel,
      s.frame == layout.frame, s.geometry.ceiling == layout.ceiling
    {
      return
    }
    let visible = window?.isVisible == true
    if reviewing {
      edit()
      message = "Displays changed. Preview the area again."
    }
    if visible { show() }
  }
  @objc func show() {
    guard !running, recovery.awake else { return }
    recovery.cancel()
    releaseIfIdle()
    if phaseItem?.title == "Checking saved desktop…" { phaseItem?.title = "Resume paused" }
    stopItem?.isEnabled = false
    permission = !DesktopConflict.active && CGPreflightScreenCaptureAccess()
    guard let s = NSScreen.panel else {
      message = "Open the built-in display first."
      return
    }
    layout = s.geometry
    multi = NSScreen.screens.count > 1
    if window == nil {
      let w = NSWindow(
        contentRect: .init(x: 0, y: 0, width: 752, height: 446), styleMask: [.titled, .closable],
        backing: .buffered, defer: false)
      w.title = "ScreenSalvage CX"
      w.isReleasedWhenClosed = false
      w.isRestorable = false
      w.contentView = NSHostingView(rootView: Editor(model: self))
      w.setContentSize(.init(width: 752, height: 446))
      window = w
      NotificationCenter.default.addObserver(
        self, selector: #selector(edit), name: NSWindow.willCloseNotification, object: w)
    }
    canPrepare()
    if !s.supported {
      message = "Trial requires a 2880 × 1864 built-in panel in a full-height mode."
    }
    window?.setFrameTopLeftPoint(.init(x: s.visibleFrame.maxX - 774, y: s.visibleFrame.maxY - 22))
    window?.makeKeyAndOrderFront(nil)
    NSApp.activate(ignoringOtherApps: true)
  }
  func preview() {
    guard !running, canPrepare(), let s = NSScreen.panel, let area else { return }
    registerShortcut()
    guard registered else {
      message = "Stop shortcut unavailable. Close the conflicting app and try again."
      return
    }
    outline?.orderOut(nil)
    let box = layout.window(area)
    let p = NSPanel(
      contentRect: box, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered,
      defer: false)
    p.hidesOnDeactivate = false
    p.isOpaque = false
    p.hasShadow = false
    p.backgroundColor = .clear
    p.ignoresMouseEvents = true
    p.level = .floating
    p.contentView = NSHostingView(rootView: Rectangle().strokeBorder(.mint, lineWidth: 4))
    p.orderFrontRegardless()
    outline = p
    reviewing = true
    tested = false
    permission = CGPreflightScreenCaptureAccess()
    lockedCrop = crop
    lockedDensity = density
    approved = snapshot()
    multi = NSScreen.screens.count > 1
    message = ""
    if !s.supported || !hasDisplayAPI() || approved == nil || !registered || !p.frame.equalTo(box) {
      approved = nil
      message = "Trial unavailable. Check shortcut, display mode, mirroring and API support."
    }
  }
  @objc func edit() {
    dismissOutline()
    releaseIfIdle()
  }
  private func dismissOutline() {
    outline?.orderOut(nil)
    outline = nil
    approved = nil
    reviewing = false
    tested = false
    message = ""
  }
  func shortcut() {
    if running || recovery.pending { stop() } else if reviewing && registered { tested = true }
  }
  func grant() {
    guard canPrepare() else { return }
    permission = CGRequestScreenCaptureAccess()
    if !permission { message = "Allow Screen Recording in System Settings, then reopen this app." }
  }
  func start() {
    guard !running, canPrepare() else { return }
    guard ready, let s = NSScreen.panel, s.supported, let approved,
      approved == snapshot(),
      let area, s.geometry.region(crop) == area, s.frame == layout.frame,
      CGPreflightScreenCaptureAccess(),
      crop == lockedCrop, density == lockedDensity, registered, hasDisplayAPI(),
      outline?.isVisible == true
    else {
      edit()
      message = "Safety checks changed. Review the outline again."
      return
    }
    let request = Request(
      crop: crop, original: approved, panel: s.number, pixels: area, scale: density,
      start: clockNow())
    // Keep ownership continuously from tested preview through worker launch.
    disarm()
    guard Restore.saved == nil else {
      edit()
      message = "Could not clear the old resume request."
      return
    }
    dismissOutline()
    launch(request)
  }
  private func launch(_ request: Request) {
    guard registered, canPrepare() else {
      resuming = nil
      releaseIfIdle()
      return
    }
    do {
      session = try Session(request: request)
      verifiedLayout = nil
      phaseItem?.title = "Trial · choose Keep within 30 seconds"
      setSave(nil)
      running = true
      stopItem?.isEnabled = true
      window?.orderOut(nil)
    } catch {
      resuming = nil
      releaseIfIdle()
      phaseItem?.title = "Trial unavailable"
      stopItem?.isEnabled = false
      message = error.localizedDescription
    }
  }
  @objc func stop() {
    disarm()
    stopItem?.isEnabled = running
    session?.stop()
  }
  func tick() {
    guard let session else {
      if (reviewing || recovery.pending) && !canPrepare() { return }
      if recovery.pending { attemptRecovery() }
      releaseIfIdle()
      return
    }
    guard !checking else { return }
    if session.process.isRunning {
      session.beat()
      if session.verified && verifiedLayout == nil && !session.stopping {
        verifiedLayout = Restore(session.request)
        phaseItem?.title = "Desktop active"
        setSave(Profile(crop: session.request.crop, density: session.request.scale))
        if let resuming, resuming == verifiedLayout {
          self.resuming = nil
          save()
        }
      }
      return
    }
    checking = true
    Task {
      for _ in 0..<25 {
        if snapshot() == session.request.original { break }
        try? await Task.sleep(for: .milliseconds(120))
      }
      let restored = snapshot() == session.request.original
      self.session = nil
      checking = false
      running = false
      releaseIfIdle()
      saveItem?.title = "Save verified profile"
      resuming = nil
      stopItem?.isEnabled = recovery.pending
      if !recovery.pending { phaseItem?.title = "Standby" }
      if !restored {
        message = "Layout differs from before. Check Displays in System Settings."
      } else if session.interrupted {
        message = "Desktop connection lost. Original display layout verified."
      } else if session.requestedStop || session.process.terminationStatus == 0 {
        message = "Stopped. Original display layout verified."
      } else {
        message = failure(session.process.terminationStatus)
      }
      if quitPending && restored {
        NSApp.reply(toApplicationShouldTerminate: true)
        return
      }
      if quitPending {
        quitPending = false
        NSApp.reply(toApplicationShouldTerminate: false)
      }
      if suspending || recovery.pending {
        suspending = false
        return
      }
      if session.shouldRetry(afterRollback: restored) {
        schedule()
        if recovery.pending { return }
      }
      if !restored { setSave(nil) }
      show()
    }
  }
  private func failure(_ status: Int32) -> String {
    switch status {
    case 21: "Trial expired or connection lost. Layout restored."
    case 30: "Check capture access and panel mode. Layout restored."
    case 31: "The 2× display mode was rejected. Try another density."
    case 32...34: "Video unavailable. Check Screen Recording permission."
    case 38: DesktopConflict.message
    case 35, 36: "The display arrangement was rejected. Layout restored."
    default: "Trial ended (\(status)). Original display layout verified."
    }
  }
  func setSave(_ p: Profile?) {
    last = p
    canSave = p != nil
    saveItem?.isEnabled = canSave
    saveItem?.title =
      managed && running ? "Save verified profile & resume" : "Save verified profile"
  }
  @objc func save() {
    guard let last else { return }
    saved.removeAll { $0 == last }
    saved.insert(last, at: 0)
    if let data = try? JSONEncoder().encode(saved) {
      UserDefaults.standard.set(data, forKey: "verified.v1")
      message = "Saved. Choose this layout under Presets."
      if managed, running, session?.verified == true, session?.stopping == false,
        let verifiedLayout, verifiedLayout.profile == last
      {
        do {
          try verifiedLayout.arm()
          pauseItem?.isEnabled = true
          phaseItem?.title = "Saved · resume enabled"
          message =
            "Saved. CX will retry this desktop after login or wake. Choose Keep within 30 seconds."
        } catch { message = "Preset saved. Could not enable resume." }
      }
      setSave(nil)
    }
  }
}
struct Profile: Codable, Equatable, Hashable {
  let crop: Crop
  let density: Double
}
