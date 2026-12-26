import Core
import SwiftUI

// System secondary text falls below 4.5:1 over the light gray map background.
private struct SupportingText: ShapeStyle {
  func resolve(in environment: EnvironmentValues) -> some ShapeStyle {
    if environment.colorSchemeContrast == .increased { return Color.primary }
    return Color.primary.opacity(environment.colorScheme == .light ? 0.73 : 0.65)
  }
}

struct Editor: View {
  @Bindable var model: Controller
  @State private var points = false
  static let size = CGSize(width: 752, height: 446)
  private func preset(_ left: Int, _ bottom: Int) {
    var c = Crop()
    c.left = left
    c.bottom = bottom
    model.crop = c
    model.message = ""
  }
  var body: some View {
    VStack(spacing: 0) {
      HStack(spacing: 9) {
        Image(systemName: "macbook").foregroundStyle(SupportingText()).font(.title3)
          .accessibilityHidden(true)
        Text("Built-in display").font(.headline)
        Text("2880 × 1864").foregroundStyle(SupportingText()).monospacedDigit()
        Spacer()
        if !model.reviewing {
          if model.canSave { Button("Save last verified", action: model.save).buttonStyle(.link) }
          Menu {
            Button("Conservative   ·   2″ left, 3″ bottom") { preset(456, 684) }
            Button("Balanced   ·   1½″ left, 2½″ bottom") { preset(342, 570) }
            Button("Light   ·   1″ left, 2″ bottom") { preset(228, 456) }
            Button("Clear margins") { preset(0, 0) }
            Divider()
            ForEach(model.saved, id: \.self) { p in
              Button(
                "Saved · L\(p.crop.left) B\(p.crop.bottom) R\(p.crop.right) T\(p.crop.top) +\(p.crop.buffer) · \(p.density.formatted())×"
              ) {
                model.crop = p.crop
                model.density = p.density
              }
            }
          } label: {
            Label("Presets", systemImage: "square.stack")
          }.menuStyle(.borderlessButton).fixedSize()
        } else {
          Label("Preview", systemImage: "viewfinder").foregroundStyle(SupportingText())
        }
      }.padding(.horizontal, 24).frame(height: 46)
      Divider()
      HStack(spacing: 0) {
        VStack(spacing: 18) {
          MapView(model: model).disabled(model.reviewing)
          if let r = model.area {
            HStack(spacing: 0) {
              Metric(title: "Usable pixels", value: "\(Int(r.width)) × \(Int(r.height))")
              Divider().frame(height: 28)
              Metric(
                title: "Desktop points",
                value: "\(Int(r.width*model.density/2)) × \(Int(r.height*model.density/2))")
              Divider().frame(height: 28)
              Metric(
                title: "Aspect ratio",
                value:
                  "\(Double(r.width/r.height).formatted(.number.precision(.fractionLength(2)))) ∶ 1"
              )
            }.frame(width: 410)
          } else {
            Label {
              Text("Leave at least 1600 × 960 pixels inside the inset.")
            } icon: {
              Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
            }.frame(height: 36)
          }
        }.frame(width: 454, height: 340)
          .background(Color(nsColor: .underPageBackgroundColor).opacity(0.44))
        Divider()
        Group {
          if model.reviewing {
            Review(model: model)
          } else {
            Controls(model: model, points: $points)
          }
        }.padding(.horizontal, 22).frame(maxWidth: .infinity)
      }.frame(height: 340)
      Divider()
      HStack(spacing: 12) {
        if model.reviewing {
          Button("Back", action: model.edit).keyboardShortcut(.cancelAction)
            .buttonStyle(.bordered).controlSize(.large)
        }
        if !model.message.isEmpty {
          EditorMessage(message: model.message)
        } else if model.reviewing {
          Label("Reverts after 30 seconds unless you choose Keep.", systemImage: "timer")
            .foregroundStyle(SupportingText())
        } else {
          Label(
            "Drag edges to crop. Arrow keys move 1 px. Hold Shift to move 10 px.",
            systemImage: "arrow.up.and.down.and.arrow.left.and.right"
          ).foregroundStyle(SupportingText())
        }
        Spacer()
        if model.reviewing {
          Button("Start trial", action: model.start).disabled(!model.ready)
        } else {
          Button("Preview area", action: model.preview).disabled(model.area == nil)
        }
      }.padding(.horizontal, 22).frame(height: 58).controlSize(.large).buttonStyle(
        .borderedProminent)
    }.frame(width: Self.size.width, height: Self.size.height)
  }
}

private struct EditorMessage: View {
  let message: String
  @State private var expanded = false

  var body: some View {
    ViewThatFits(in: .vertical) {
      Text(message).fixedSize(horizontal: false, vertical: true)
      HStack {
        Text(message).lineLimit(2).accessibilityLabel(message)
        Button("Details") { expanded = true }
          .buttonStyle(.bordered).controlSize(.regular).fixedSize()
          .accessibilityLabel("Show full message")
          .popover(isPresented: $expanded) {
            ScrollView {
              Text(message).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading)
            }.scrollBounceBehavior(.basedOnSize).frame(width: 340, height: 160).padding()
          }
      }
    }.frame(maxHeight: 38)
  }
}

private struct Metric: View {
  let title: String
  let value: String
  var body: some View {
    VStack(spacing: 3) {
      Text(value).font(.system(size: 14, weight: .medium, design: .rounded)).monospacedDigit()
      Text(title).font(.callout).foregroundStyle(SupportingText())
    }.frame(maxWidth: .infinity)
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(title).accessibilityValue(value)
  }
}

struct Controls: View {
  @Bindable var model: Controller
  @Binding var points: Bool
  private func field(
    _ title: String, _ key: WritableKeyPath<Crop, Int>, _ symbol: String, _ horizontal: Bool
  ) -> some View {
    let scale = points ? (horizontal ? model.layout.sx : model.layout.sy) : 1
    let limit = key == \.buffer ? 80 : (horizontal ? 2680 : 1704)
    let value = Binding<Int>(
      get: { Int((Double(model.crop[keyPath: key]) * scale).rounded()) },
      set: { n in
        var c = model.crop
        c[keyPath: key] = min(limit, Int((Double(min(5000, max(0, n))) / scale).rounded()))
        if c.left + c.right <= 2680 && c.top + c.bottom <= 1704 {
          model.crop = c
          model.message = ""
        }
      })
    return HStack(spacing: 9) {
      Image(systemName: symbol).foregroundStyle(SupportingText()).frame(width: 18)
        .accessibilityHidden(true)
      Text(title)
      Spacer()
      HStack(spacing: 5) {
        TextField(title, value: value, format: .number.grouping(.never)).textFieldStyle(.plain)
          .labelsHidden().multilineTextAlignment(.trailing).monospacedDigit().frame(width: 48)
          .accessibilityLabel("\(title) in \(points ? "points":"pixels")")
        Text(points ? "pt" : "px").font(.callout).foregroundStyle(SupportingText())
        Stepper(title, value: value, in: 0...Int((Double(limit) * scale).rounded())).labelsHidden()
          .accessibilityLabel("Adjust \(title)")
          .accessibilityValue("\(value.wrappedValue) \(points ? "points" : "pixels")")
          .controlSize(.small)
      }.padding(.horizontal, 7).frame(height: 28)
        .background(.primary.opacity(0.055), in: .rect(cornerRadius: 7))
        .overlay { RoundedRectangle(cornerRadius: 7).stroke(.primary.opacity(0.08)) }
    }
  }
  var body: some View {
    VStack(spacing: 8) {
      HStack {
        Text("Margins").font(.headline)
        Spacer()
        Picker("Units", selection: $points) {
          Text("Pixels").tag(false)
          Text("Points").tag(true)
        }.pickerStyle(.segmented).labelsHidden().frame(width: 124).controlSize(.small)
      }.padding(.bottom, 3)
      field("Left", \.left, "rectangle.lefthalf.inset.filled", true)
      field("Right", \.right, "rectangle.righthalf.inset.filled", true)
      field("Top", \.top, "rectangle.tophalf.inset.filled", false)
      field("Bottom", \.bottom, "rectangle.bottomhalf.inset.filled", false)
      field("Safety inset", \.buffer, "rectangle.inset.filled", true)
      Divider().padding(.vertical, 3)
      HStack {
        Text("Display scale").font(.headline)
        Spacer()
        Text("Retina 2×").font(.callout).foregroundStyle(SupportingText())
      }
      Picker("Display scale", selection: $model.density) {
        Text("Larger").tag(1.0)
        Text("Balanced").tag(1.25)
        Text("More room").tag(1.5)
      }.pickerStyle(.segmented).labelsHidden().help(
        "Larger text, balanced text, or more space for windows")
      Text("Reserves \(model.layout.ceiling) px above the desktop.").font(.callout).foregroundStyle(
        SupportingText()
      ).frame(maxWidth: .infinity, alignment: .leading)
    }
  }
}

struct Review: View {
  @Bindable var model: Controller
  var body: some View {
    VStack(alignment: .leading, spacing: 13) {
      Text("Check all four edges").font(.title3.bold())
      Text("The mint outline should fit entirely on working pixels.").foregroundStyle(
        SupportingText()
      )
      .fixedSize(horizontal: false, vertical: true)
      Divider()
      Label(
        model.tested ? "Stop shortcut tested" : "Test the stop shortcut",
        systemImage: model.tested ? "checkmark.circle.fill" : "keyboard"
      ).font(.headline)
      HStack(spacing: 5) {
        ForEach(["⌃", "⌥", "⌘", "S"], id: \.self) { key in
          Text(key).font(.title3.weight(.medium)).frame(width: 36, height: 30)
            .background(.primary.opacity(0.075), in: .rect(cornerRadius: 6))
            .overlay { RoundedRectangle(cornerRadius: 6).stroke(.primary.opacity(0.15)) }
        }
      }.accessibilityElement(children: .ignore).accessibilityLabel("Control Option Command S")
      Text("Press Control + Option + Command + S to stop at any time.").font(.callout)
        .foregroundStyle(SupportingText()).fixedSize(horizontal: false, vertical: true)
      if model.permission {
        Label("Screen Recording allowed", systemImage: "checkmark.circle.fill").font(.headline)
      } else {
        Button("Allow Screen Recording…", action: model.grant)
      }
      Divider()
      Text(
        model.multi
          ? "Extended mode keeps the current main display and Dock."
          : "This desktop becomes your main display during the trial."
      ).font(.callout).foregroundStyle(SupportingText()).fixedSize(
        horizontal: false, vertical: true)
    }
  }
}
