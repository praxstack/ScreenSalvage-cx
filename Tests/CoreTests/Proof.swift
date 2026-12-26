import CoreGraphics
import XCTest
@testable import Core
final class Proof: XCTestCase {
    func testFrame() throws {
        for origin in [CGPoint.zero, CGPoint(x:-1920,y:430)] {
            let panel = CGRect(origin:origin,size:CGSize(width:1920,height:1243))
            let l = Layout(frame: panel,topInset:38)
            let area = try XCTUnwrap(l.region(Crop()))
            XCTAssertEqual(area,CGRect(x:468,y:69,width:2400,height:1098))
            let w = l.window(area)
            XCTAssertLessThanOrEqual(w.maxY,panel.maxY-38)
            XCTAssertGreaterThanOrEqual(w.minX,panel.minX+312)
            XCTAssertGreaterThanOrEqual(w.minY,panel.minY+464)
            let t = CGRect(x:-1200,y:-200,width:1200,height:549)
            let f = Layout.fit(t.size,in:w)
            XCTAssertEqual(Layout.pointer(CGPoint(x:f.midX,y:f.midY),image:f,target:t),CGPoint(x:-600,y:74.5))
            XCTAssertNil(Layout.pointer(.init(x:f.minX-1,y:f.midY),image:f,target:t))
        }
    }
    func testLease() {
        var l = Lease(now:0)
        for t in 1..<30 { XCTAssertTrue(l.accept(.pulse, now:Double(t))) }
        XCTAssertFalse(l.accept(.keep,now:30))
        XCTAssertFalse(l.accept(.pulse,now:31))
        l = Lease(now:0)
        XCTAssertTrue(l.accept(.keep,now:1))
        XCTAssertFalse(l.accept(.pulse,now:4))
        l = Lease(now:0)
        XCTAssertFalse(l.accept(.stop,now:0))
        XCTAssertFalse(l.accept(.keep,now:0))
    }
    func testPipeClosure() throws {
        let pipe = Pipe(), proc = Process()
        proc.executableURL = URL(fileURLWithPath:"/usr/bin/wc")
        proc.arguments = ["-c"]
        proc.standardInput = pipe
        try proc.run()
        try pipe.fileHandleForWriting.close()
        proc.waitUntilExit()
        XCTAssertEqual(proc.terminationStatus,0)
    }
}
