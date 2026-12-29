@main
enum VerifyRouteLifetime {
    static func main() {
        var route = RouteLifetime()
        let first = route.begin("first")
        precondition(route.end("first"))
        let shutdown = route.generation
        precondition(route.canShutDown(shutdown))
        precondition(!route.end("first"))

        // Build 52 exited halfway through this second session.
        let second = route.begin("second")
        precondition(!route.canShutDown(shutdown))
        precondition(!route.end("first"))
        precondition(route.generation == second && route.generation != first)

        // Overlapping activation requests can also complete out of order.
        let replacement = route.begin("replacement")
        precondition(replacement != second)
        precondition(!route.end("second"))
        precondition(!route.receiverExpired(connected: false, now: 1))
        precondition(!route.receiverExpired(connected: false, now: 5.9))
        precondition(!route.receiverExpired(connected: true, now: 6))
        precondition(!route.receiverExpired(connected: false, now: 9))
        precondition(route.receiverExpired(connected: false, now: 14))
        let renewed = route.begin("replacement")
        precondition(renewed != replacement)
        precondition(!route.receiverExpired(connected: false, now: 15))
        precondition(route.end("replacement"))
        precondition(!route.receiverExpired(connected: false, now: 30))
        precondition(!route.canShutDown(shutdown))
        precondition(route.canShutDown(route.generation))
        print("Stale stops and shutdowns rejected. Current teardown accepted.")
    }
}
