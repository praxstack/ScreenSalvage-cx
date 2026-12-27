import AppKit
import Bridge
import Core

@MainActor final class Trial: NSObject {
  let wire = Wire(input: STDIN_FILENO, output: STDOUT_FILENO)
  let request: Request
  var lease: Lease
  let video = Stream()
  private var display: UInt32 = 0
  private var expected: Snapshot?
  private var projection: NSPanel?
  private var projectionFrame: CGRect?
  private var banner: NSPanel?
  private let countdown = NSTextField(labelWithString: "")
  private var active = false

  init(_ request: Request) {
    self.request = request
    lease = Lease(now: request.start)
  }
  func start(dry: Bool) {
    guard controllerIsParent(), request.start <= clockNow(), clockNow() - request.start < 4 else {
      exit(20)
    }
    var first: UInt8 = 0
    guard read(0, &first, 1) == 1, first == 1 else { exit(20) }
    NSWorkspace.shared.notificationCenter.addObserver(
      self, selector: #selector(end), name: NSWorkspace.willSleepNotification, object: nil)
    NSWorkspace.shared.notificationCenter.addObserver(
      self, selector: #selector(end), name: NSWorkspace.screensDidSleepNotification, object: nil)
    NSWorkspace.shared.notificationCenter.addObserver(
      self, selector: #selector(end), name: NSWorkspace.sessionDidResignActiveNotification,
      object: nil)
    Task {
      while true {
        guard wire.poll(&lease, now: clockNow(), allowKeep: false), wire.send(1) else { exit(21) }
        if let expected {
          guard video.health.healthy(now: clockNow()) else { exit(34) }
          guard snapshot() == expected,
            expected[display]?.bounds
              == (extendedFrame ?? .init(origin: .zero, size: video.view.target.size)),
            projection?.screen?.number == request.panel,
            projection?.isVisible == true, projection?.frame == projectionFrame
          else { exit(35) }
        }
        countdown.stringValue =
          "Can you see all four edges?   \(max(0,Int(ceil(lease.deadline-clockNow())))) s"
        try? await Task.sleep(for: .milliseconds(200))
      }
    }
    if !dry {
      Task { do { try await run() } catch { exit(34) } }
    }
  }
  @objc func end() { exit(0) }
  @objc func keep() {
    guard active, lease.accept(.keep, now: clockNow()), wire.send(2) else { exit(21) }
    banner?.orderOut(nil)
  }
  private var extendedFrame: CGRect?
  private func verify(requireOrigins: Bool = true) -> Bool {
    guard let now = snapshot(), now.count == request.original.count + 1,
      let state = now[display], state.pixels == request.resolution,
      state.bounds.width * 2 == state.pixels.width, state.bounds.height * 2 == state.pixels.height,
      CGDisplayIsBuiltin(display) == 0, request.original[display] == nil,
      NSScreen.screens.contains(where: { $0.number == display && $0.backingScaleFactor == 2 })
    else { return false }
    if requireOrigins && request.original.count > 1 {
      guard let extendedFrame, state.bounds == extendedFrame else { return false }
    }
    for (id, prior) in request.original {
      guard let present = now[id], present.pixels == prior.pixels, present.mode == prior.mode,
        prior.bounds.size == present.bounds.size
      else { return false }
      if requireOrigins && request.original.count > 1 && present != prior { return false }
    }
    return true
  }
  private func arrangeExtended() async throws {
    guard let originalMain = request.original.first(where: { $0.value.main })?.key,
      originalMain == CGMainDisplayID(), verify(requireOrigins: false),
      let slot = Placement.extensionFrame(
        around: request.original.values.map(\.bounds),
        size: CGDisplayBounds(display).size)
    else { exit(35) }
    var config: CGDisplayConfigRef?
    guard CGBeginDisplayConfiguration(&config) == .success, let cfg = config else { exit(36) }
    extendedFrame = slot
    // WindowServer may insert our display between two physical displays.
    // Move it out first and put every original back in the same atomic commit.
    let positions =
      [(display, slot.origin)] + request.original.map { ($0.key, $0.value.bounds.origin) }
    for (number, point) in positions {
      guard CGConfigureDisplayOrigin(cfg, number, Int32(point.x), Int32(point.y)) == .success
      else {
        CGCancelDisplayConfiguration(cfg)
        exit(36)
      }
    }
    guard CGCompleteDisplayConfiguration(cfg, .forAppOnly) == .success else { exit(36) }
    for _ in 0..<24 {
      if verify(), CGDisplayBounds(display) == slot { return }
      try await Task.sleep(for: .milliseconds(75))
    }
    exit(35)
  }
  private func promote() {
    var config: CGDisplayConfigRef?
    guard CGBeginDisplayConfiguration(&config) == .success, let cfg = config else { exit(36) }
    let bounds = CGDisplayBounds(display)
    guard CGConfigureDisplayOrigin(cfg, display, 0, 0) == .success,
      CGConfigureDisplayOrigin(cfg, request.panel, Int32(bounds.width), Int32(bounds.height) - 8)
        == .success
    else {
      CGCancelDisplayConfiguration(cfg)
      exit(36)
    }
    guard CGCompleteDisplayConfiguration(cfg, .forAppOnly) == .success else { exit(36) }
  }
  private func run() async throws {
    guard CGPreflightScreenCaptureAccess(), let s = NSScreen.panel, s.supported,
      s.number == request.panel,
      s.geometry.region(request.crop) == request.pixels, snapshot() == request.original,
      [1.0, 1.25, 1.5].contains(request.scale)
    else { exit(30) }
    let size = request.resolution
    guard !DesktopConflict.active else { exit(38) }
    display = createDesktop(UInt32(size.width), UInt32(size.height))
    guard display != 0, request.original[display] == nil else { exit(31) }
    for _ in 0..<50 {
      if verify(requireOrigins: false) { break }
      try await Task.sleep(for: .milliseconds(80))
    }
    guard verify(requireOrigins: false) else {
      if let state = snapshot()?[display],
        state.pixels != size
          || state.bounds.size != CGSize(width: size.width / 2, height: size.height / 2)
      {
        exit(31)
      }
      exit(35)
    }
    guard CGMainDisplayID() == request.original.first(where: { $0.value.main })?.key else {
      exit(35)
    }
    guard !DesktopConflict.active else { exit(38) }
    if request.original.count > 1 { try await arrangeExtended() }
    video.view.wantsLayer = true
    video.view.layer?.contentsGravity = .resizeAspect
    try await video.start(display, size: size)
    guard verify() else { exit(35) }
    if request.original.count == 1 {
      try await video.close()
      guard !DesktopConflict.active else { exit(38) }
      promote()
      try await Task.sleep(for: .milliseconds(500))
      guard CGMainDisplayID() == display, verify(),
        CGDisplayBounds(request.panel).origin == CGPoint(x: size.width / 2, y: size.height / 2 - 8)
      else { exit(36) }
      try await video.start(display, size: size)
    }
    guard verify(), let physical = NSScreen.panel,
      let source = NSScreen.screens.first(where: { $0.number == display }),
      let geometry = snapshot(), let state = geometry[display], video.complete,
      request.original.count > 1
        ? state.bounds == extendedFrame : (state.main && state.bounds.origin == .zero)
    else { exit(35) }
    let area = physical.geometry.window(request.pixels)
    guard physical.frame.contains(area), physical.geometry.ceiling <= Int(request.pixels.minY)
    else { exit(35) }
    let window = NSPanel(
      contentRect: area, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered,
      defer: false)
    window.isFloatingPanel = true
    window.level = .floating
    window.hidesOnDeactivate = false
    window.hasShadow = false
    window.collectionBehavior = [
      .canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .canJoinAllApplications, .ignoresCycle,
    ]
    window.backgroundColor = .black
    video.view.target = state.bounds
    window.contentView = video.view
    window.setFrame(area, display: true)
    window.orderFrontRegardless()
    projection = window
    projectionFrame = area
    guard window.frame.equalTo(area), window.screen?.number == request.panel else { exit(35) }
    expected = geometry
    showConfirmation(on: source)
    active = true
    guard CGWarpMouseCursorPosition(CGPoint(x: state.bounds.midX, y: state.bounds.midY)) == .success
    else { exit(37) }
  }
  private func showConfirmation(on screen: NSScreen) {
    let box = NSRect(x: screen.frame.midX - 212, y: screen.frame.midY - 28, width: 424, height: 56)
    let p = NSPanel(
      contentRect: box, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered,
      defer: false)
    p.hidesOnDeactivate = false
    p.level = .statusBar
    p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .canJoinAllApplications]
    countdown.frame = NSRect(x: 14, y: 18, width: 242, height: 20)
    p.contentView?.addSubview(countdown)
    for (name, x, action) in [("Stop", 254, #selector(end)), ("Keep", 334, #selector(keep))] {
      let b = NSButton(title: name, target: self, action: action)
      b.frame = NSRect(x: x, y: 11, width: 78, height: 34)
      p.contentView?.addSubview(b)
    }
    p.setFrame(box, display: true)
    p.orderFrontRegardless()
    guard p.screen?.number == display else { exit(35) }
    banner = p
  }
}
