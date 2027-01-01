import AppKit
import Bridge
import Core

struct Restore: Codable, Equatable {
  let version: String
  let profile: Profile
  let pixels: CGRect
  let screens: [String: DisplayState]
  let panel: String

  // Use permanent display identifiers. WindowServer numbers can change after login.
  static func id(_ number: UInt32) -> String? {
    guard let uuid = CGDisplayCreateUUIDFromDisplayID(number)?.takeRetainedValue() else {
      return nil
    }
    return CFUUIDCreateString(nil, uuid) as String
  }
  init?(_ request: Request) {
    var connected: [String: DisplayState] = [:]
    for (number, state) in request.original {
      guard let key = Self.id(number), connected.updateValue(state, forKey: key) == nil else {
        return nil
      }
    }
    guard let panelID = Self.id(request.panel), connected[panelID] != nil else { return nil }
    screens = connected
    panel = panelID
    profile = Profile(crop: request.crop, density: request.scale)
    pixels = request.pixels
    version = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "dev"
  }

  static var file: URL {
    #if DEBUG
      if CommandLine.arguments.contains("--check-recovery") {
        return URL.temporaryDirectory.appending(path: "ScreenSalvage-CX-\(getpid())/resume-v1.json")
      }
    #endif
    return CXHome.appending(path: "resume-v1.json")
  }
  static var saved: Restore? {
    guard let data = try? Data(contentsOf: file) else { return nil }
    return try? JSONDecoder().decode(Self.self, from: data)
  }
  static func clear() throws {
    if FileManager.default.fileExists(atPath: file.path) {
      try FileManager.default.removeItem(at: file)
    }
  }
  func arm() throws { try JSONEncoder().encode(self).write(to: Self.file, options: .atomic) }

  static var console: [String: Any] { CGSessionCopyCurrentDictionary() as? [String: Any] ?? [:] }
  static func onConsole(_ user: [String: Any]) -> Bool {
    user[kCGSessionOnConsoleKey] as? Bool == true
  }
  static func locked(_ user: [String: Any]) -> Bool {
    user["CGSSessionScreenIsLocked"] as? Bool == true
  }
  func matches(_ request: Request, profiles: [Profile]) -> Bool {
    profiles.contains(profile) && Restore(request) == self
  }
  @MainActor func request(profiles: [Profile]) -> Request? {
    let user = Self.console
    guard Self.onConsole(user), !Self.locked(user),
      !DesktopConflict.active,
      let s = NSScreen.panel, s.supported, hasDisplayAPI(),
      [1.0, 1.25, 1.5].contains(profile.density),
      s.geometry.region(profile.crop) == pixels,
      let connected = snapshot(), CGPreflightScreenCaptureAccess()
    else { return nil }
    let candidate = Request(
      crop: profile.crop, original: connected, panel: s.number, pixels: pixels,
      scale: profile.density, start: clockNow())
    return matches(candidate, profiles: profiles) ? candidate : nil
  }
}

#if DEBUG
  @MainActor func checkRecovery() throws -> Never {
    let folder = Restore.file.deletingLastPathComponent()
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
    // Any screen will do for these records, so a Mac without a built-in panel (CI) can run this.
    guard let display = NSScreen.panel ?? NSScreen.main, let before = snapshot(),
      let pixels = display.geometry.region(Crop())
    else { exit(54) }
    let request = Request(
      crop: Crop(), original: before, panel: display.number, pixels: pixels, scale: 1.25,
      start: clockNow())
    let record = Restore(request)!
    precondition(Restore.onConsole(["kCGSSessionOnConsoleKey": true]))
    precondition(!Restore.onConsole([:]))
    precondition(Restore.onConsole(Restore.console))
    precondition(Restore.locked(["CGSSessionScreenIsLocked": true]))
    print("PASS console, lock and missing-session gates")
    precondition(Restore.saved == nil)
    try Data("{".utf8).write(to: Restore.file)
    precondition(Restore.saved == nil)
    try record.arm()
    let decoded = Restore.saved!
    precondition(!decoded.matches(request, profiles: []))
    precondition(decoded.matches(request, profiles: [record.profile]))
    var changed = before
    changed.removeValue(forKey: display.number)
    let bad = Request(
      crop: Crop(), original: changed, panel: display.number, pixels: pixels, scale: 1.25,
      start: clockNow())
    precondition(!decoded.matches(bad, profiles: [record.profile]))
    let scaled = Request(
      crop: Crop(), original: before, panel: display.number, pixels: pixels, scale: 1.5,
      start: clockNow())
    precondition(!decoded.matches(scaled, profiles: [record.profile]))
    try Restore.clear()
    precondition(Restore.saved == nil && snapshot() == before)
    try FileManager.default.removeItem(at: folder)
    print(
      "PASS missing, corrupt, unsaved, saved, screen removal, changed scale, consume and unchanged displays"
    )
    exit(0)
  }
#endif
