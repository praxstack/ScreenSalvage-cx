#if DEBUG
  import SwiftUI
  import Core
  // Render only our own view hierarchy with fixture data. Never read the display.
  @MainActor func checkEditor() {
    let model = Controller()
    let view = NSHostingView(
      rootView: Editor(model: model).background(Color(nsColor: .windowBackgroundColor)))
    let panel = NSWindow(
      contentRect: .init(x: 0, y: 0, width: 752, height: 446), styleMask: [.borderless],
      backing: .buffered, defer: false)
    panel.contentView = view
    for stage in ["crop", "review"] {
      model.reviewing = stage == "review"
      model.multi = true
      model.layout = Layout(frame: CGRect(x: 0, y: 0, width: 1920, height: 1243), topInset: 38)
      RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.3))
      view.layoutSubtreeIfNeeded()
      guard let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { exit(41) }
      view.cacheDisplay(in: view.bounds, to: rep)
      guard let data = rep.representation(using: .png, properties: [:]) else { exit(42) }
      do { try data.write(to: URL(fileURLWithPath: ".build/\(stage).png")) } catch { exit(43) }
      print(stage, view.bounds, view.fittingSize)
    }
    exit(0)
  }
#endif
