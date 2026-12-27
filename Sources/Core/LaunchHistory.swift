import Foundation

/// Called under the supervisor's exclusive instance lock. Charge the independent
/// safety copy first so even repeated damage to the primary cannot reset the limit.
public enum LaunchHistory {
  public enum Admission: Equatable { case normal, repaired, blocked }

  public static func admit(in dir: URL, boot: String, now: Double) throws -> Admission {
    let fm = FileManager.default
    let primary = dir.appending(path: "starts.json")
    let safety = dir.appending(path: "starts.safety.json")
    var damaged = false
    var budgets: [LaunchBudget] = []
    for file in [primary, safety] {
      guard fm.fileExists(atPath: file.path) else { continue }
      let bytes = try Data(contentsOf: file)
      if let budget = try? JSONDecoder().decode(LaunchBudget.self, from: bytes),
        budget.isValid(boot: boot, now: now)
      {
        budgets.append(budget)
      } else {
        // Keep one forensic copy per file. Don't move the original until the
        // resume request is disabled and the new history is durably written.
        try bytes.write(to: file.appendingPathExtension("invalid"), options: .atomic)
        damaged = true
      }
    }
    if damaged {
      let intent = dir.appending(path: "resume-v1.json")
      if fm.fileExists(atPath: intent.path) { try fm.removeItem(at: intent) }
    }
    // Either copy can be newer after a crash. Keep the most restrictive
    // valid history and enforce both budgets during this admission.
    var updated = LaunchBudget()
    for var budget in budgets.isEmpty ? [LaunchBudget()] : budgets {
      guard budget.admit(boot: boot, now: now) else { return .blocked }
      if budget.isStricter(than: updated) { updated = budget }
    }
    let encoded = try JSONEncoder().encode(updated)
    try encoded.write(to: safety, options: .atomic)
    try encoded.write(to: primary, options: .atomic)
    return damaged ? .repaired : .normal
  }
}
