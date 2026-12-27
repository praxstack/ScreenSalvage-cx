import Foundation
import Testing

@testable import Core

private func fixture(_ body: (URL) throws -> Void) throws {
  let dir = URL.temporaryDirectory.appending(path: UUID().uuidString)
  try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: false)
  defer { try? FileManager.default.removeItem(at: dir) }
  try body(dir)
}

@Test func damagedHistoryDisarmsAndChargesEveryStart() throws {
  try fixture { dir in
    let record = dir.appending(path: "starts.json")
    let intent = dir.appending(path: "resume-v1.json")
    let bad = Data("{".utf8)
    try bad.write(to: intent)
    for n in 0...3 {
      try bad.write(to: record)
      let outcome = try LaunchHistory.admit(in: dir, boot: "one", now: Double(n))
      #expect(outcome == (n == 3 ? .blocked : .repaired))
      #expect(!FileManager.default.fileExists(atPath: intent.path))
      let backup = try Data(contentsOf: record.appendingPathExtension("invalid"))
      #expect(backup == bad)
    }
    #expect(try LaunchHistory.admit(in: dir, boot: "two", now: 1) == .repaired)
    #expect(try LaunchHistory.admit(in: dir, boot: "two", now: 2) == .normal)
  }
}

@Test func malformedAndUnreadableStateAreDifferent() throws {
  try fixture { dir in
    let record = dir.appending(path: "starts.json")
    let unsafe = Data(#"{"boot":"this","starts":[999999]}"#.utf8)
    try unsafe.write(to: record)
    #expect(try LaunchHistory.admit(in: dir, boot: "this", now: 5) == .repaired)
    try FileManager.default.removeItem(at: record)
    try FileManager.default.createDirectory(at: record, withIntermediateDirectories: false)
    #expect(throws: (any Error).self) {
      try LaunchHistory.admit(in: dir, boot: "this", now: 6)
    }
  }
}

@Test func validHistoryPreservesIntentAndRecoversAfterCooldown() throws {
  try fixture { dir in
    let intent = dir.appending(path: "resume-v1.json")
    let data = Data("fixture".utf8)
    try data.write(to: intent)
    for now in [1.0, 10, 15] {
      #expect(try LaunchHistory.admit(in: dir, boot: "one", now: now) == .normal)
    }
    #expect(try LaunchHistory.admit(in: dir, boot: "one", now: 120) == .blocked)
    #expect(try LaunchHistory.admit(in: dir, boot: "one", now: 121) == .normal)
    #expect(try Data(contentsOf: intent) == data)
  }
}
