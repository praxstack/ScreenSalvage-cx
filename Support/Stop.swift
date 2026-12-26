import AppKit

let id = "org.praxstack.ScreenSalvageCX"
let dir = URL.applicationSupportDirectory.appending(
  path: "ScreenSalvage CX", directoryHint: .isDirectory)
let resume = dir.appending(path: "resume-v1.json")
try? FileManager.default.removeItem(at: resume)
DistributedNotificationCenter.default().postNotificationName(
  .init(id + ".rollback"), object: nil, userInfo: nil, deliverImmediately: true)
let apps = NSRunningApplication.runningApplications(withBundleIdentifier: id)
Thread.sleep(forTimeInterval: 1.2)
for app in apps where !app.isTerminated { app.terminate() }
Thread.sleep(forTimeInterval: 1.5)
for app in apps where !app.isTerminated {
  // Avoid immediately relaunching a frozen controller on explicit emergency quit.
  try? Data().write(to: dir.appending(path: "force-stop"), options: .atomic)
  app.forceTerminate()
}
try? FileManager.default.removeItem(at: resume)
