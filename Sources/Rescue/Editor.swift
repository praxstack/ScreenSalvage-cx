import Core
import SwiftUI

struct Editor: View {
  @Bindable var model: Controller
  @State private var points = false
  private func preset(_ left: Int, _ bottom: Int) {
    var c = Crop()
    c.left = left
    c.bottom = bottom
    model.crop = c
  }
  var body: some View {
    VStack(alignment: .leading, spacing: 13) {
      HStack {
        Label(
          model.reviewing ? "Check the outline" : "Choose the usable area",
          systemImage: model.reviewing ? "checkmark.shield" : "crop"
        )
        .font(.title2.bold())
        Spacer()
        if !model.reviewing {
          if model.canSave { Button("Save last verified", action: model.save) }
          Menu("Presets") {
            Button("Conservative • 2″ left, 3″ bottom") { preset(456, 684) }
            Button("Balanced • 1½″ left, 2½″ bottom") { preset(342, 570) }
            Button("Light • 1″ left, 2″ bottom") { preset(228, 456) }
            Divider()
            ForEach(model.saved, id: \.self) { p in
              Button(
                "Saved • L\(p.crop.left) B\(p.crop.bottom) R\(p.crop.right) T\(p.crop.top) +\(p.crop.buffer) · \(p.density.formatted())×"
              ) {
                model.crop = p.crop
                model.density = p.density
              }
            }
          }.frame(width: 114)
        }
      }
      HStack(alignment: .top, spacing: 24) {
        VStack(alignment: .leading, spacing: 9) {
          MapView(model: model).disabled(model.reviewing)
          if let r = model.area {
            Text(
              "\(Int(r.width*model.density/2)) × \(Int(r.height*model.density/2)) pt  ·  \(Double(r.width/r.height).formatted(.number.precision(.fractionLength(2))))∶1  ·  Retina 2×"
            ).monospacedDigit().bold()
          } else {
            Text("Leave at least 1600 × 960 px after padding.").foregroundStyle(.orange)
          }
          Text(
            model.reviewing
              ? "The mint border marks the actual usable area."
              : "Drag a handle or draw outside. Arrows move by 1 px."
          ).font(.callout).foregroundStyle(.secondary)
        }
        if model.reviewing { Review(model: model) } else { Controls(model: model, points: $points) }
      }
      Divider()
      HStack {
        if model.reviewing { Button("Back", action: model.edit) }
        Text(
          model.message.isEmpty
            ? (model.reviewing
              ? "Reverts in 30 seconds unless kept." : "Preview leaves display settings unchanged.")
            : model.message
        )
        .font(.callout).foregroundStyle(.secondary).lineLimit(2).fixedSize(
          horizontal: false, vertical: true)
        Spacer()
        if model.reviewing {
          Button("Start trial", action: model.start).buttonStyle(.borderedProminent).disabled(
            !model.ready)
        } else {
          Button("Preview area", action: model.preview).buttonStyle(.borderedProminent).disabled(
            model.area == nil)
        }
      }.frame(minHeight: 30)
    }.padding(20).frame(width: 678, height: 396)
  }
}

struct Controls: View {
  @Bindable var model: Controller
  @Binding var points: Bool
  private func field(_ title: String, _ key: WritableKeyPath<Crop, Int>, horizontal: Bool)
    -> some View
  {
    let scale = points ? (horizontal ? model.layout.sx : model.layout.sy) : 1
    let value = Binding<Int>(
      get: { Int((Double(model.crop[keyPath: key]) * scale).rounded()) },
      set: { number in
        var c = model.crop
        let maxValue = key == \.buffer ? 80 : (horizontal ? 2680 : 1704)
        let px = Int((Double(min(5000, max(0, number))) / scale).rounded())
        c[keyPath: key] = min(maxValue, px)
        if c.left + c.right <= 2680 && c.top + c.bottom <= 1704 { model.crop = c }
      })
    return HStack {
      Text(title)
      Spacer()
      TextField(title, value: value, format: .number.grouping(.never)).labelsHidden()
        .multilineTextAlignment(.trailing).frame(width: 72).monospacedDigit()
        .accessibilityLabel("\(title) in \(points ? "points":"pixels")")
      Stepper(title, value: value, in: 0...5000).labelsHidden().accessibilityLabel(
        "Adjust \(title)")
    }
  }
  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      Picker("Units", selection: $points) {
        Text("Pixels").tag(false)
        Text("Points").tag(true)
      }.pickerStyle(.segmented).labelsHidden()
      field("Left", \.left, horizontal: true)
      field("Bottom", \.bottom, horizontal: false)
      field("Right", \.right, horizontal: true)
      field("Top", \.top, horizontal: false)
      field("Safety inset", \.buffer, horizontal: true)
      Divider()
      Picker("Text", selection: $model.density) {
        Text("Larger").tag(1.0)
        Text("Balanced").tag(1.25)
        Text("More room").tag(1.5)
      }
      Text("Top clearance of \(model.layout.ceiling) px is automatic.").font(.callout)
        .foregroundStyle(.secondary)
    }.frame(maxWidth: .infinity)
  }
}

struct Review: View {
  @Bindable var model: Controller
  var body: some View {
    VStack(alignment: .leading, spacing: 11) {
      Label(
        model.tested ? "Stop shortcut tested" : "Test the stop shortcut",
        systemImage: model.tested ? "checkmark.circle.fill" : "keyboard"
      ).font(.headline)
      Text("⌃ ⌥ ⌘ S").font(.title.bold()).monospaced()
      Text("Control + Option + Command + S stops the trial at any time.").fixedSize(
        horizontal: false, vertical: true)
      Divider()
      if model.permission {
        Label("Screen Recording allowed", systemImage: "checkmark.circle")
      } else {
        Button("Allow Screen Recording…", action: model.grant)
      }
      Text(
        model.multi
          ? "Extended mode keeps your current main display. Menus and Dock may stay there."
          : "The trial temporarily makes the new desktop main. Check its menus and Dock before choosing Keep."
      ).font(.callout).fixedSize(horizontal: false, vertical: true)
    }.frame(maxWidth: .infinity, alignment: .leading)
  }
}
