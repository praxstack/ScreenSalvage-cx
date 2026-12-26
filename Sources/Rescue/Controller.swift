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
  var ready: Bool { tested && permission && reviewing && approved != nil && area != nil }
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

  func applicationDidFinishLaunching(_ notification: Notification) {
    registered = registerStop({ MainActor.assumeIsolated { Controller.shared.shortcut() } })
    permission = CGPreflightScreenCaptureAccess()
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
    for (name, action) in [
      ("Calibrate…", #selector(show)), ("Stop     ⌃⌥⌘S", #selector(stop)),
      ("Save verified profile", #selector(save)), ("Quit ScreenSalvage CX", #selector(quit)),
    ] {
      let item = menu.addItem(withTitle: name, action: action, keyEquivalent: "")
      item.target = self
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
    show()
    #if DEBUG
      if CommandLine.arguments.contains("--preview-check") {
        Task {
          let before = snapshot()
          let first = window?.frame ?? .zero
          guard registered, !ready, let area, layout.window(area).contains(first) else { exit(50) }
          preview()
          try? await Task.sleep(for: .milliseconds(550))
          print(
            "Editor", first, "outline", outline?.frame as Any, "eligible", approved != nil, "armed",
            tested)
          guard reviewing, !tested, !ready, approved != nil, outline?.isVisible == true,
            outline?.frame == layout.window(area), snapshot() == before
          else { exit(51) }
          edit()
          guard !reviewing, outline == nil, !ready, snapshot() == before else { exit(52) }
          exit(0)
        }
      }
    #endif
    Task {
      while true {
        tick()
        try? await Task.sleep(for: .milliseconds(220))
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
      stop()
      return .terminateLater
    }
    return .terminateNow
  }
  @objc func quit() { NSApp.terminate(nil) }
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
    guard !running else { return }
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
    if !registered { message = "Shortcut unavailable. Quit conflicting apps and reopen." }
    if !s.supported {
      message = "Trial requires a 2880 × 1864 built-in panel in a full-height mode."
    }
    window?.setFrameTopLeftPoint(.init(x: s.visibleFrame.maxX - 774, y: s.visibleFrame.maxY - 22))
    window?.makeKeyAndOrderFront(nil)
    NSApp.activate(ignoringOtherApps: true)
  }
  func preview() {
    outline?.orderOut(nil)
    guard let s = NSScreen.panel, let area else { return }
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
    outline?.orderOut(nil)
    outline = nil
    approved = nil
    reviewing = false
    tested = false
    message = ""
  }
  func shortcut() {
    if running { stop() } else if reviewing && registered { tested = true }
  }
  func grant() {
    permission = CGRequestScreenCaptureAccess()
    if !permission { message = "Allow Screen Recording in System Settings, then reopen this app." }
  }
  func start() {
    guard ready, !running, let s = NSScreen.panel, s.supported, let approved,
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
    edit()
    do {
      session = try Session(request: request)
      setSave(nil)
      running = true
      stopItem?.isEnabled = true
      window?.orderOut(nil)
    } catch { message = error.localizedDescription }
  }
  @objc func stop() { session?.stop() }
  func tick() {
    guard let session, !checking else { return }
    if session.process.isRunning {
      session.beat()
      if session.verified && last == nil
        && !saved.contains(Profile(crop: session.request.crop, density: session.request.scale))
      {
        setSave(Profile(crop: session.request.crop, density: session.request.scale))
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
      stopItem?.isEnabled = false
      if !restored {
        message = "Layout differs from before. Check Displays in System Settings."
      } else if session.stopping || session.process.terminationStatus == 0 {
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
      show()
    }
  }
  private func failure(_ status: Int32) -> String {
    switch status {
    case 21: "Trial expired or connection lost. Layout restored."
    case 30: "Check capture access and panel mode. Layout restored."
    case 31: "The 2× display mode was rejected. Try another density."
    case 32...34: "Video unavailable. Check Screen Recording permission."
    case 35, 36: "The display arrangement was rejected. Layout restored."
    default: "Trial ended (\(status)). Original display layout verified."
    }
  }
  func setSave(_ p: Profile?) {
    last = p
    canSave = p != nil
    saveItem?.isEnabled = canSave
  }
  @objc func save() {
    guard let last else { return }
    saved.removeAll { $0 == last }
    saved.insert(last, at: 0)
    if let data = try? JSONEncoder().encode(saved) {
      UserDefaults.standard.set(data, forKey: "verified.v1")
      message = "Saved. Choose this layout under Presets."
      setSave(nil)
    }
  }
}
struct Profile: Codable, Equatable, Hashable {
  let crop: Crop
  let density: Double
}
