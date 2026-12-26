import CoreGraphics
import Foundation

public struct Crop: Codable, Equatable, Sendable {
    public var left = 456, top = 0, right = 0, bottom = 684, buffer = 12
    public init() {}
}

public struct Layout: Sendable {
    public static let width = 2880.0, height = 1864.0
    public let frame: CGRect
    public let ceiling: Int
    public var sx: Double { frame.width / Self.width }
    public var sy: Double { frame.height / Self.height }
    public init(frame: CGRect, topInset: Double) {
        self.frame = frame
        ceiling = Int(ceil(topInset * Self.height / frame.height))
    }
    public func region(_ c: Crop) -> CGRect? {
        guard [c.left,c.right,c.top,c.bottom,c.buffer].allSatisfy({ (0...2880).contains($0) }),
              c.buffer <= 80 else { return nil }
        let x = c.left + c.buffer, y = max(c.top, ceiling) + c.buffer
        let w = Int(Self.width) - x - c.right - c.buffer
        let h = Int(Self.height) - y - c.bottom - c.buffer
        guard w >= 1600, h >= 960 else { return nil }
        return CGRect(x:x,y:y,width:w - w % 2,height:h - h % 2)
    }
    public func window(_ pixels: CGRect) -> CGRect {
        let x = ceil(frame.minX + pixels.minX*sx), y = ceil(frame.maxY - pixels.maxY*sy)
        return CGRect(x:x, y:y, width:floor(frame.minX + pixels.maxX*sx)-x,
                      height:floor(frame.maxY - pixels.minY*sy)-y)
    }
    public static func fit(_ size: CGSize, in box: CGRect) -> CGRect {
        let k = min(box.width/size.width, box.height/size.height)
        let w = size.width*k, h = size.height*k
        return CGRect(x:box.midX-w/2, y:box.midY-h/2,width:w,height:h)
    }
    // Input in AppKit coordinates, output in Quartz global coordinates.
    public static func pointer(_ p: CGPoint, image: CGRect, target: CGRect) -> CGPoint? {
        guard image.contains(p), !image.isEmpty, !target.isEmpty else { return nil }
        return CGPoint(x:target.minX + min(target.width-1, (p.x-image.minX)*target.width/image.width),
                       y:target.minY + min(target.height-1, (image.maxY-p.y)*target.height/image.height))
    }
}
