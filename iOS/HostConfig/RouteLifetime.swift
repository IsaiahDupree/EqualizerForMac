/// MediaDevice callbacks for a retired session can arrive after a new selection.
/// A delayed activation or shutdown may only finish in the generation that started it.
struct RouteLifetime {
    private(set) var sessionID: String?
    private(set) var generation: UInt64 = 0

    mutating func begin(_ id: String) -> UInt64 {
        generation &+= 1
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
