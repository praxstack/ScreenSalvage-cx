import AppKit
import Core
import IOSurface
import ScreenCaptureKit

@MainActor final class VideoView: NSView {
  var target = CGRect.zero
  var surface: CVPixelBuffer?
  override func mouseUp(with event: NSEvent) {
    let image = Layout.fit(target.size, in: bounds)
    if let q = Layout.pointer(
      convert(event.locationInWindow, from: nil), image: image, target: target)
    {
      CGWarpMouseCursorPosition(q)
    }
  }
  override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

@MainActor final class Stream: NSObject, @preconcurrency SCStreamOutput, SCStreamDelegate {
  let view = VideoView()
  private var capture: SCStream?
  var health = FrameHealth()
  var complete: Bool { health.ready }
  var expected = CGSize.zero

  func start(_ id: UInt32, size: CGSize) async throws {
    let all = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
    guard let source = all.displays.first(where: { $0.displayID == id }),
      CGDisplayIsBuiltin(id) == 0
    else { exit(32) }
    let filter = SCContentFilter(display: source, excludingWindows: [])
    let config = SCStreamConfiguration()
    expected = size
    config.width = Int(size.width)
    config.height = Int(size.height)
    config.queueDepth = 3
    config.minimumFrameInterval = CMTime(value: 1, timescale: 60)
    config.showsCursor = true
    config.capturesAudio = false
    config.pixelFormat = kCVPixelFormatType_32BGRA
    config.captureResolution = .best
    let stream = SCStream(filter: filter, configuration: config, delegate: self)
    capture = stream
    try stream.addStreamOutput(self, type: .screen, sampleHandlerQueue: .main)
    try await stream.startCapture()
    for _ in 0..<60 {
      if complete { return }
      try await Task.sleep(for: .milliseconds(50))
    }
    exit(33)
  }
  func close() async throws {
    let old = capture
    capture = nil
    try await old?.stopCapture()
    health = FrameHealth()
  }
  nonisolated func stream(_ stream: SCStream, didStopWithError error: Error) { exit(34) }
  func stream(
    _ stream: SCStream, didOutputSampleBuffer sample: CMSampleBuffer, of type: SCStreamOutputType
  ) {
    guard stream === capture, type == .screen else { return }
    guard sample.isValid,
      let info = CMSampleBufferGetSampleAttachmentsArray(sample, createIfNecessary: false)
        as? [[SCStreamFrameInfo: Any]],
      let raw = info.first?[.status] as? Int, let status = SCFrameStatus(rawValue: raw)
    else {
      health.record(.malformed, now: clockNow())
      return
    }
    switch status {
    case .blank, .suspended, .stopped: exit(34)
    case .complete: break
    case .idle:
      health.record(.idle, now: clockNow())
      return
    case .started: return
    @unknown default: exit(34)
    }
    guard let buffer = sample.imageBuffer,
      CVPixelBufferGetWidth(buffer) == Int(expected.width),
      CVPixelBufferGetHeight(buffer) == Int(expected.height),
      let surface = CVPixelBufferGetIOSurface(buffer)?.takeUnretainedValue()
    else {
      health.record(.malformed, now: clockNow())
      return
    }
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    view.layer?.contents = surface
    view.surface = buffer
    CATransaction.commit()
    health.record(.image, now: clockNow())
  }
}
