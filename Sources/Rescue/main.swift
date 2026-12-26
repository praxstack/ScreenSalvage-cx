import AppKit
import Bridge
import Core
_ = NSApplication.shared
guard let s = NSScreen.screens.first(where:{CGDisplayIsBuiltin(($0.deviceDescription[.init("NSScreenNumber")] as! UInt32)) != 0}) else {exit(2)}
let layout = Layout(frame:s.frame, topInset:max(s.safeAreaInsets.top,s.frame.maxY-s.visibleFrame.maxY))
guard let area = layout.region(Crop()), hasDisplayAPI(), registerStop({ print("received") }) else {exit(3)}
print("API and hotkey registration OK",area,layout.window(area))
print("Capture preflight for probe only",CGPreflightScreenCaptureAccess())
