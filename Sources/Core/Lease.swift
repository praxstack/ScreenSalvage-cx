public struct Lease: Sendable {
    public private(set) var kept = false
    public private(set) var stopped = false
    public let deadline: Double
    private var lastPulse: Double
    public init(now: Double) { deadline = now+30; lastPulse = now }
    public enum Event { case tick, pulse, keep, stop }
    @discardableResult public mutating func accept(_ event: Event, now: Double) -> Bool {
        if stopped || event == .stop || now-lastPulse >= 4 || (!kept && now >= deadline) {
            stopped = true
            return false
        }
        if event == .pulse { lastPulse = now }
        if event == .keep { kept = true }
        return true
    }
}
