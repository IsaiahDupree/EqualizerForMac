@main
enum VerifyRouteLifetime {
    static func main() {
        var route = RouteLifetime()
        let first = route.begin("first")
        precondition(route.activation(first, acknowledged: false, elapsed: 0.81) == .wait)
        precondition(route.activation(first, acknowledged: true, elapsed: 1.5) == .ready)
        precondition(route.activation(first, acknowledged: false, elapsed: 3) == .expired)
        precondition(route.end("first"))
        let shutdown = route.generation
        precondition(route.canShutDown(shutdown))
        precondition(!route.end("first"))

        // Build 52 exited halfway through this second session.
        let second = route.begin("second")
        precondition(route.activation(first, acknowledged: true, elapsed: 1) == .superseded)
        precondition(route.activation(first, acknowledged: false, elapsed: 4) == .superseded)
        precondition(!route.setDelivery(true, for: "first"))
        precondition(route.setDelivery(true, for: "second"))
        precondition(!route.setDelivery(true, for: "second"))
        precondition(route.setDelivery(false, for: "second"))
        let paused = route.deliveryGeneration
        precondition(route.canStopSender(paused))
        precondition(route.setDelivery(true, for: "second"))
        precondition(!route.canStopSender(paused))
        precondition(route.setDelivery(false, for: "second"))
        let stopped = route.deliveryGeneration
        precondition(!route.canStopSender(paused))
        precondition(route.canStopSender(stopped))
        precondition(!route.canShutDown(shutdown))
        precondition(!route.end("first"))
        precondition(route.generation == second && route.generation != first)

        // Overlapping activation requests can also complete out of order.
        let replacement = route.begin("replacement")
        precondition(!route.canStopSender(stopped))
        precondition(!route.setDelivery(false, for: "second"))
        precondition(replacement != second)
        precondition(!route.end("second"))
        precondition(!route.receiverExpired(connected: false, now: 1))
        precondition(!route.receiverExpired(connected: false, now: 5.9))
        precondition(!route.receiverExpired(connected: true, now: 6))
        precondition(!route.receiverExpired(connected: false, now: 9))
        precondition(route.receiverExpired(connected: false, now: 14))
        let renewed = route.begin("replacement")
        precondition(renewed != replacement)
        precondition(route.activation(replacement, acknowledged: true, elapsed: 1) == .superseded)
        precondition(!route.receiverExpired(connected: false, now: 15))
        precondition(route.end("replacement"))
        precondition(!route.receiverExpired(connected: false, now: 30))
        precondition(!route.canShutDown(shutdown))
        precondition(route.canShutDown(route.generation))
        print("Stale stops and shutdowns rejected. Current teardown accepted.")
    }
}
