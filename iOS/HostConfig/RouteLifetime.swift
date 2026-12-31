/// MediaDevice callbacks for a retired session can arrive after a new selection.
/// A delayed activation or shutdown may only finish in the generation that started it.
struct RouteLifetime {
    private(set) var sessionID: String?
    private(set) var generation: UInt64 = 0
    private(set) var delivering = false
    private(set) var deliveryGeneration: UInt64 = 0

    // TCP can connect to a suspended process's backlog. Wait for the
    // receiver's acknowledgement, and never finish a superseded selection.
    enum Activation { case wait, ready, expired, superseded }
    func activation(_ ticket: UInt64, acknowledged: Bool, elapsed: Double) -> Activation {
        guard ticket == generation, sessionID != nil else { return .superseded }
        guard elapsed < 3 else { return .expired }
        return acknowledged ? .ready : .wait
    }

    mutating func setDelivery(_ active: Bool, for id: String) -> Bool {
        guard sessionID == id, delivering != active else { return false }
        deliveryGeneration &+= 1
        delivering = active
        return true
    }

    func canStopSender(_ ticket: UInt64) -> Bool {
        sessionID != nil && !delivering && ticket == deliveryGeneration
    }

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
        deliveryGeneration &+= 1
        delivering = false
        disconnectedAt = nil
        sessionID = id
        return generation
    }

    mutating func end(_ id: String) -> Bool {
        guard sessionID == id else { return false }
        generation &+= 1
        sessionID = nil
        delivering = false
        return true
    }

    func canShutDown(_ ticket: UInt64) -> Bool {
        generation == ticket && sessionID == nil
    }
}
