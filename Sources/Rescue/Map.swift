import Core
import SwiftUI

struct MapView: View {
  @Bindable var model: Controller
  @State private var initial: Crop?
  @FocusState private var focus: Bool
  private let k = 388.0 / 2880
  private func scaled(_ r: CGRect) -> CGRect {
    CGRect(x: r.minX * k, y: r.minY * k, width: r.width * k, height: r.height * k)
  }
  private func drag(_ value: DragGesture.Value) {
    focus = true
    let base = initial ?? model.crop
    initial = base
    let p = value.startLocation
    let q = value.location
    model.crop = base.dragged(
      start: .init(x: (p.x - 8) / k, y: (p.y - 8) / k),
      end: .init(x: (q.x - 8) / k, y: (q.y - 8) / k), tolerance: 80)
  }
  func nudge(_ direction: MoveCommandDirection, shift: Bool) {
    guard !model.reviewing else { return }
    let delta: CGFloat = shift ? 10 : 1
    let start = CGPoint(x: model.crop.raw.midX, y: model.crop.raw.midY)
    var end = start
    switch direction {
    case .left: end.x -= delta
    case .right: end.x += delta
    case .up: end.y -= delta
    case .down: end.y += delta
    default: return
    }
    model.crop = model.crop.dragged(start: start, end: end, tolerance: 0)
  }
  var body: some View {
    let r = scaled(model.crop.raw)
    Canvas { ctx, size in
      let bounds = CGRect(origin: .zero, size: size)
      ctx.fill(Path(bounds), with: .color(Color(red: 0.105, green: 0.109, blue: 0.135)))
      var dots = Path()
      for x in stride(from: 4, through: 388, by: 8) {
        for y in stride(from: 4, through: 251, by: 8) {
          dots.addEllipse(in: CGRect(x: Double(x), y: Double(y), width: 1.4, height: 1.4))
        }
      }
      ctx.fill(dots, with: .color(.white.opacity(0.23)))
      if let region = model.area {
        let safe = scaled(region)
        Landscape.draw(ctx, in: safe)
      }
      let notch = CGRect(x: size.width / 2 - 19, y: -4, width: 38, height: 11)
      ctx.fill(Path(roundedRect: notch, cornerRadius: 4), with: .color(.black))
      ctx.stroke(
        Path(r), with: .color(model.area == nil ? .orange : .white.opacity(0.83)), lineWidth: 1)
      if !model.reviewing {
        for x in [r.minX, r.midX, r.maxX] {
          for y in [r.minY, r.midY, r.maxY] where x != r.midX || y != r.midY {
            let handle = Path(
              roundedRect: CGRect(
                x: min(size.width - 6, max(0, x - (x == r.midX ? 9 : 3))),
                y: min(size.height - 6, max(0, y - (y == r.midY ? 9 : 3))),
                width: x == r.midX ? 18 : 6, height: y == r.midY ? 18 : 6), cornerRadius: 3)
            ctx.stroke(handle, with: .color(.black.opacity(0.52)), lineWidth: 2)
            ctx.fill(handle, with: .color(.white))
          }
        }
      }
    }
    .frame(width: 388, height: 1864 * k)
    .padding(8)
    .background(.black, in: .rect(cornerRadius: 16))
    .overlay { RoundedRectangle(cornerRadius: 16).stroke(.white.opacity(0.22), lineWidth: 1) }
    .shadow(color: .black.opacity(0.25), radius: 9, y: 6)
    .contentShape(Rectangle())
    .gesture(DragGesture(minimumDistance: 0).onChanged(drag).onEnded { _ in initial = nil })
    .focusable(!model.reviewing).focused($focus)
    .onMoveCommand { nudge($0, shift: NSEvent.modifierFlags.contains(.shift)) }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("Display crop")
    .accessibilityHint(
      model.reviewing
        ? ""
        : "Resize with the margin fields. Arrow keys move one pixel. Hold Shift to move ten."
    )
    .accessibilityValue(
      "Left \(model.crop.left), top \(model.crop.top), right \(model.crop.right), bottom \(model.crop.bottom) pixels"
    )
  }
}
