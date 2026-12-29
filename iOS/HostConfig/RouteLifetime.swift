/// MediaDevice callbacks for a retired session can arrive after a new selection.
/// A delayed activation or shutdown may only finish in the generation that started it.
struct RouteLifetime {
    private(set) var sessionID: String?
    private(set) var generation: UInt64 = 0

    private var disconnectedAt: Double?

    // Observe the connection, never the amplitude. Give the host a short
    // relaunch window before reporting that this route can no longer play.
    mutating func receiverExpired(connected: Bool, now: Double) -> Bool {
        guard sessionID != nil, !connected else {
            disconnectedAt = nil
            return false
        }
        if let disconnectedAt { return now - disconnectedAt >= 5 }
        disconnectedAt = now
        return false
    }

    mutating func begin(_ id: String) -> UInt64 {
        generation &+= 1
        disconnectedAt = nil
        sessionID = id
        return generation
    }

    mutating func end(_ id: String) -> Bool {
        guard sessionID == id else { return false }
        generation &+= 1
        sessionID = nil
        return true
    }

    func canShutDown(_ ticket: UInt64) -> Bool {
        generation == ticket && sessionID == nil
    }
}
