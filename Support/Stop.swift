import AppKit

let id = "org.praxstack.ScreenSalvageCX"
DistributedNotificationCenter.default().postNotificationName(
  .init(id + ".rollback"), object: nil, userInfo: nil, deliverImmediately: true)
let apps = NSRunningApplication.runningApplications(withBundleIdentifier: id)
Thread.sleep(forTimeInterval: 1.2)
for app in apps where !app.isTerminated { app.terminate() }
Thread.sleep(forTimeInterval: 1.5)
for app in apps where !app.isTerminated { app.forceTerminate() }
