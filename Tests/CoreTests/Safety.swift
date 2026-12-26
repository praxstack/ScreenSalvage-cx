import CoreGraphics
import XCTest

@testable import Core

final class Safety: XCTestCase {
  func testDrag() {
    var c = Crop()
    c.left = 600
    c.right = 160
    c.top = 200
    c.bottom = 500
    let r = c.raw
    for x in [r.minX, r.midX, r.maxX] {
      for y in [r.minY, r.midY, r.maxY] {
        let new = c.dragged(
          start: .init(x: x, y: y), end: .init(x: x + 10, y: y + 7), tolerance: 70)
        if x == r.midX && y == r.midY {
          XCTAssertEqual(new.raw, r.offsetBy(dx: 10, dy: 7))
        } else {
          XCTAssertEqual(new.left, c.left + (x == r.minX ? 10 : 0))
          XCTAssertEqual(new.right, c.right - (x == r.maxX ? 10 : 0))
          XCTAssertEqual(new.top, c.top + (y == r.minY ? 7 : 0))
          XCTAssertEqual(new.bottom, c.bottom - (y == r.maxY ? 7 : 0))
        }
      }
    }
    let draw = c.dragged(start: .init(x: 50, y: 50), end: .init(x: 2500, y: 1500), tolerance: 70)
    XCTAssertEqual(draw.raw, CGRect(x: 50, y: 50, width: 2450, height: 1450))
  }
  func testBoundsAndBuffer() {
    let l = Layout(frame: .init(x: 0, y: 0, width: 1440, height: 932), topInset: 32)
    var c = Crop()
    c.left = Int.max
    XCTAssertNil(l.region(c))
    c.left = 0
    c.buffer = -1
    XCTAssertNil(l.region(c))
    c.buffer = 13
    c.bottom = 1000
    XCTAssertNil(l.region(c))
    c.bottom = 0
    c.top = 1
    XCTAssertEqual(l.region(c)?.minY, 77)
  }
  func testEveryCorner() throws {
    let target = CGRect(x: -1500, y: 437, width: 1500, height: 686)
    let fit = Layout.fit(target.size, in: CGRect(x: 200, y: -200, width: 1300, height: 700))
    for u in [0.0, 0.5, 0.9999] {
      for v in [0.0, 0.5, 0.9999] {
        let p = CGPoint(x: fit.minX + u * fit.width, y: fit.minY + v * fit.height)
        let q = try XCTUnwrap(Layout.pointer(p, image: fit, target: target))
        XCTAssertTrue(target.contains(q))
        XCTAssertEqual(q.x, target.minX + target.width * u, accuracy: 1)
        XCTAssertEqual(q.y, target.minY + target.height * (1 - v), accuracy: 1)
      }
    }
  }
  func testKeepIsConditional() {
    var l = Lease(now: 0)
    for t in 1...60 {
      XCTAssertTrue(l.accept(.pulse, now: Double(t)))
      if t == 28 { XCTAssertTrue(l.accept(.keep, now: 28)) }
    }
    XCTAssertFalse(l.accept(.tick, now: 64))
    XCTAssertFalse(l.accept(.pulse, now: 65))
  }
  func testWire() throws {
    let a = Pipe()
    let b = Pipe()
    let parent = Wire(
      input: a.fileHandleForReading.fileDescriptor, output: b.fileHandleForWriting.fileDescriptor)
    let child = Wire(
      input: b.fileHandleForReading.fileDescriptor, output: a.fileHandleForWriting.fileDescriptor)
    var l = Lease(now: 0)
    XCTAssertTrue(child.send(1))
    XCTAssertTrue(child.send(2))
    XCTAssertTrue(parent.poll(&l, now: 1, allowKeep: true))
    XCTAssertTrue(l.kept)
    XCTAssertTrue(parent.send(2))
    var childLease = Lease(now: 0)
    XCTAssertFalse(child.poll(&childLease, now: 1, allowKeep: false))
    try a.fileHandleForWriting.close()
    XCTAssertFalse(parent.poll(&l, now: 2, allowKeep: true))
  }
}
extension Safety {
  func testFrameHealth() {
    var h = FrameHealth()
    h.record(.idle, now: 0)
    XCTAssertFalse(h.healthy(now: 0))
    h.record(.image, now: 1)
    h.record(.idle, now: 10)
    XCTAssertTrue(h.healthy(now: 21))
    XCTAssertFalse(h.healthy(now: 22))
    h.record(.image, now: 23)
    h.record(.malformed, now: 24)
    h.record(.idle, now: 26)
    XCTAssertFalse(h.healthy(now: 27))
    h.record(.image, now: 28)
    XCTAssertTrue(h.healthy(now: 28))
  }
}
extension Safety {
  func testPlaceOutsideExistingScreens() throws {
    let laptop = CGRect(x: 0, y: 0, width: 1920, height: 1243)
    let external = CGRect(x: 1920, y: 163, width: 1920, height: 1080)
    let size = CGSize(width: 2068, height: 1219)
    for group in [
      [laptop, external], [external, laptop], [laptop, external.offsetBy(dx: -3840, dy: -500)],
    ] {
      let v = try XCTUnwrap(Placement.extensionFrame(around: group, size: size))
      XCTAssertEqual(v.maxX, group.map(\.minX).min())
      XCTAssertTrue(group.allSatisfy({ $0.intersection(v).isEmpty }))
      XCTAssertTrue(group.contains { $0.minX == v.maxX && $0.minY + 8 == v.maxY })
    }
  }
}
