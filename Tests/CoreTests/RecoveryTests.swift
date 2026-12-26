import Foundation
import Testing

@testable import Core

@Test func restartStormIsBoundedAcrossProcessReplacements() throws {
  var budget = LaunchBudget()
  for now in [10.0, 15, 20] {
    #expect(budget.admit(boot: "first", now: now) == true)
    budget = try JSONDecoder().decode(LaunchBudget.self, from: JSONEncoder().encode(budget))
  }
  #expect(budget.admit(boot: "first", now: 21) == false)
  #expect(budget.admit(boot: "first", now: 19) == false)
  #expect(budget.admit(boot: "first", now: 129.99) == false)
  #expect(budget.admit(boot: "first", now: 130) == true)
  #expect(budget.admit(boot: "second", now: 1) == true)
  #expect(budget.admit(boot: "", now: 1) == false)
  #expect(budget.admit(boot: "second", now: .infinity) == false)
}

@Test func delayedLoginRetriesAreFinite() {
  var r = Recovery()
  #expect(r.step(900) == .waiting)
  r.schedule(0)
  for t in [5.0, 7, 11, 19, 35] {
    r.schedule(t - 1)
    #expect(r.step(t - 0.01) == .waiting)
    #expect(r.step(t) == .check)
  }
  #expect(r.step(65) == .expired)
  #expect(!r.pending)
  #expect(r.step(1000) == .waiting)
}

@Test func independentWakeSourcesAndDuplicateNotifications() {
  var r = Recovery()
  r.schedule(0)
  for reason in [Recovery.Block.lock, .system, .display, .user, .lock] {
    r.suspend(reason)
  }
  for reason in [Recovery.Block.system, .display, .display, .user] {
    r.wake(reason, now: 700)
    #expect(!r.awake)
    #expect(r.step(701) == .waiting)
  }
  r.wake(.lock, now: 702)
  r.wake(.lock, now: 704)
  #expect(r.awake)
  #expect(r.step(706) == .waiting)
  #expect(r.step(707) == .check)
  r.cancel()
  r.suspend(.system)
  r.wake(.system, now: 900)
  #expect(r.step(3000) == .waiting)
}

@Test func sleepRestartsAnInterruptedCountdown() {
  var r = Recovery()
  r.schedule(10)
  #expect(r.step(16) == .check)
  r.suspend(.system)
  #expect(r.step(10000) == .waiting)
  r.wake(.system, now: 10001)
  #expect(r.step(10005) == .waiting)
  #expect(r.step(10006) == .check)
}
