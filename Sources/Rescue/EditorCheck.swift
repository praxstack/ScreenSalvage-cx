#if DEBUG
  import Core
  import SwiftUI

  // Render only our own view hierarchy with fixture data. Never read the display.
  @MainActor func checkEditor() {
    let model = Controller()
    model.layout = Layout(frame: CGRect(x: 0, y: 0, width: 1920, height: 1243), topInset: 38)
    let map = MapView(model: model)
    let initial = model.crop
    map.nudge(.left, shift: false)
    map.nudge(.down, shift: true)
    precondition(model.crop.left == initial.left - 1 && model.crop.top == 10)
    precondition(model.crop.raw.size == initial.raw.size)
    model.reviewing = true
    let locked = model.crop
    map.nudge(.right, shift: false)
    precondition(model.crop == locked)
    model.reviewing = false
    map.nudge(.up, shift: true)
    map.nudge(.right, shift: false)
    precondition(model.crop == initial)

    let size = CGSize(width: 752, height: 446)
    let panel = NSWindow(
      contentRect: CGRect(origin: .zero, size: size), styleMask: [.borderless],
      backing: .buffered, defer: false)
    let output = URL(fileURLWithPath: ".build", isDirectory: true)
    do {
      try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
    } catch {
      print(error)
      exit(43)
    }
    let paused =
      "Saved desktop paused. Check the connected screens and Screen Recording access before trying again."
    let longMessage =
      paused + " Open System Settings and check the arrangement under Displays. "
      + "If a monitor is missing, reconnect it and check the cables. Then choose Privacy & Security, "
      + "open Screen & System Audio Recording, and check access for ScreenSalvage CX. Quit and reopen the app."
    for dark in [false, true] {
      panel.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
      let view = NSHostingView(
        rootView: Editor(model: model).background(Color(nsColor: .windowBackgroundColor))
          .environment(\.locale, Locale(identifier: "en_US"))
          .environment(\.layoutDirection, .leftToRight)
          .environment(\.colorScheme, dark ? .dark : .light))
      panel.contentView = view
      for stage in ["crop", "invalid", "paused", "review", "recovery"] {
        model.reviewing = stage == "review" || stage == "recovery"
        model.multi = stage == "review"
        model.crop = initial
        if stage == "invalid" { model.crop.bottom = 1000 }
        model.message = stage == "paused" ? paused : (stage == "recovery" ? longMessage : "")
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.1))
        view.layoutSubtreeIfNeeded()
        let name = stage + (dark ? "-dark" : "")
        precondition(!panel.isVisible && !model.running, name)
        precondition(view.bounds.size == size && view.fittingSize == size, name)
        guard let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { exit(41) }
        view.cacheDisplay(in: view.bounds, to: rep)
        guard let data = rep.representation(using: .png, properties: [:]) else { exit(42) }
        do { try data.write(to: output.appendingPathComponent("\(name).png")) } catch {
          print(error)
          exit(43)
        }

        var buttons = [NSButton]()
        var fields = [NSTextField]()
        func inspect(_ v: NSView) {
          if let b = v as? NSButton { buttons.append(b) }
          if let f = v as? NSTextField, f.isEditable { fields.append(f) }
          for child in v.subviews { inspect(child) }
        }
        inspect(view)
        let footer = buttons.filter { $0.convert($0.bounds, to: nil).midY < 58 }
          .sorted { $0.accessibilityFrame().minX < $1.accessibilityFrame().minX }
        let enabled: [Bool] =
          switch stage {
          case "invalid": [false]
          case "review": [true, false]  // Back, Start trial
          case "recovery": [true, true, false]  // Back, Details, Start trial
          default: [true]  // Preview area
          }
        precondition(footer.map { $0.isAccessibilityEnabled() } == enabled, "\(name): actions")
        let strip = panel.convertToScreen(CGRect(x: 0, y: 0, width: size.width, height: 58))
        var edge = strip.minX
        for action in footer {
          let rect = action.accessibilityFrame()
          precondition(strip.contains(rect) && !rect.isEmpty && rect.minX > edge, "\(name): footer")
          edge = rect.maxX
        }
        precondition(fields.count == (model.reviewing ? 0 : 5), "\(name): margin fields")
        precondition(
          fields.allSatisfy {
            $0.isAccessibilityEnabled() && !$0.stringValue.isEmpty
              && !$0.accessibilityFrame().isEmpty && panel.frame.contains($0.accessibilityFrame())
          }, "\(name): input accessibility")
        guard let color = rep.colorAt(x: 10, y: 10)?.usingColorSpace(.sRGB),
          color.alphaComponent > 0.9, (color.brightnessComponent < 0.5) == dark
        else {
          print("\(name): missing or incorrect appearance")
          exit(44)
        }

        if stage == "review" {
          // Deliver Escape only to this offscreen window. Never generate the global stop shortcut.
          guard
            let escape = NSEvent.keyEvent(
              with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0,
              windowNumber: panel.windowNumber, context: nil, characters: "\u{1B}",
              charactersIgnoringModifiers: "\u{1B}", isARepeat: false, keyCode: 53),
            panel.performKeyEquivalent(with: escape), !model.reviewing
          else {
            print("\(name): Escape did not return to editing")
            exit(45)
          }
        }
        print("PASS", name, view.bounds, "fields", fields.count, "actions", enabled)
      }
    }
    exit(0)
  }
#endif
