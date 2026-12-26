import Core
import SwiftUI

struct MapView: View {
  @Bindable var model: Controller
  @State private var initial: Crop?
  @FocusState private var focus: Bool
  private let k = 0.125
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
      start: .init(x: p.x / k, y: p.y / k), end: .init(x: q.x / k, y: q.y / k), tolerance: 80)
  }
  private func nudge(_ direction: MoveCommandDirection) {
    let delta: CGFloat = NSEvent.modifierFlags.contains(.shift) ? 10 : 1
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
      ctx.fill(Path(bounds), with: .color(Color(red: 0.105, green: 0.137, blue: 0.2)))
      var stripes = Path()
      for x in stride(from: -240, through: 360, by: 10) {
        stripes.move(to: .init(x: x, y: 0))
        stripes.addLine(to: .init(x: x + 240, y: 240))
      }
      ctx.stroke(stripes, with: .color(.orange.opacity(0.38)), lineWidth: 1.5)
      if let region = model.area {
        let safe = scaled(region)
        ctx.fill(
          Path(safe),
          with: .linearGradient(
            .init(colors: [
              Color(red: 0.04, green: 0.35, blue: 0.39), Color(red: 0.06, green: 0.22, blue: 0.34),
            ]), startPoint: safe.origin, endPoint: .init(x: safe.maxX, y: safe.maxY)))
        ctx.stroke(Path(safe), with: .color(.mint.opacity(0.8)), lineWidth: 1)
        ctx.draw(
          Text("Usable desktop").font(.headline).foregroundStyle(.white),
          at: .init(x: safe.midX, y: safe.midY - 9))
        ctx.draw(
          Text("\(Int(region.width)) × \(Int(region.height)) px").font(.callout.monospacedDigit())
            .foregroundStyle(.mint), at: .init(x: safe.midX, y: safe.midY + 11))
      }
      ctx.fill(
        Path(roundedRect: CGRect(x: 162, y: -6, width: 36, height: 13), cornerRadius: 4),
        with: .color(.black))
      ctx.stroke(Path(r), with: .color(.white), lineWidth: 1.6)
      for x in [r.minX, r.midX, r.maxX] {
        for y in [r.minY, r.midY, r.maxY] where x != r.midX || y != r.midY {
          let handle = Path(
            roundedRect: CGRect(
              x: min(351, max(1, x - 4)), y: min(224, max(1, y - 4)), width: 8, height: 8),
            cornerRadius: 2)
          ctx.fill(handle, with: .color(.white))
          ctx.stroke(handle, with: .color(.black.opacity(0.45)), lineWidth: 1)
        }
      }
    }
    .frame(width: 360, height: 233)
    .clipShape(.rect(cornerRadius: 7))
    .contentShape(Rectangle())
    .gesture(DragGesture(minimumDistance: 0).onChanged(drag).onEnded { _ in initial = nil })
    .focusable().focused($focus).onMoveCommand(perform: nudge)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(
      "Display crop. Use the four margin fields to resize, or arrow keys to move."
    )
    .accessibilityValue(
      "Left \(model.crop.left), top \(model.crop.top), right \(model.crop.right), bottom \(model.crop.bottom) pixels"
    )
  }
}
