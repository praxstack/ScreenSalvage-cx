import AppKit
import Core

extension NSScreen {
  var number: CGDirectDisplayID {
    (deviceDescription[.init("NSScreenNumber")] as? NSNumber)?.uint32Value ?? 0
  }
  static var panel: NSScreen? { screens.first { CGDisplayIsBuiltin($0.number) != 0 } }
  var geometry: Layout {
    Layout(frame: frame, topInset: max(safeAreaInsets.top, frame.maxY - visibleFrame.maxY))
  }
  var supported: Bool {
    guard CGDisplayRotation(number) == 0,
      let list = CGDisplayCopyAllDisplayModes(number, nil) as? [CGDisplayMode],
      list.contains(where: { $0.pixelWidth == 2880 && $0.pixelHeight == 1864 }),
      abs(frame.width / frame.height - 2880.0 / 1864) < 0.003
    else { return false }
    let mm = CGDisplayScreenSize(number)
    return (320...350).contains(mm.width) && (205...228).contains(mm.height)
  }
}

struct DisplayState: Equatable, Codable {
  let bounds: CGRect
  let pixels: CGSize
  let main: Bool
  let mode: Int32
}
typealias Snapshot = [CGDirectDisplayID: DisplayState]
@MainActor func snapshot() -> Snapshot? {
  var count: UInt32 = 0
  var ids = [CGDirectDisplayID](repeating: 0, count: 32)
  guard CGGetOnlineDisplayList(32, &ids, &count) == .success, count > 0, count < 32 else {
    return nil
  }
  var result: Snapshot = [:]
  for id in ids.prefix(Int(count)) {
    guard CGDisplayIsInMirrorSet(id) == 0, CGDisplayIsActive(id) != 0,
      let mode = CGDisplayCopyDisplayMode(id)
    else { return nil }
    result[id] = DisplayState(
      bounds: CGDisplayBounds(id), pixels: CGSize(width: mode.pixelWidth, height: mode.pixelHeight),
      main: CGMainDisplayID() == id, mode: mode.ioDisplayModeID)
  }
  return result
}

struct Request: Codable {
  let crop: Crop
  let original: Snapshot
  let panel: UInt32
  let pixels: CGRect
  let scale: Double
  let start: Double
  var resolution: CGSize {
    CGSize(width: floor(pixels.width * scale / 2) * 2, height: floor(pixels.height * scale / 2) * 2)
  }
}
func clockNow() -> Double { ProcessInfo.processInfo.systemUptime }

/// A desktop may outlive the other application's process briefly during rollback.
@MainActor enum DesktopConflict {
  static let message =
    "ScreenSalvage is in use. CX will stay idle until the other desktop is closed."
  static var active: Bool {
    !NSRunningApplication.runningApplications(withBundleIdentifier: "local.screensalvage.app")
      .isEmpty
      || NSScreen.screens.contains { $0.localizedName == "ScreenSalvage" }
  }
}
