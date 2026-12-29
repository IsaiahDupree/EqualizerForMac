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
        precondition(route.end("replacement"))
        precondition(!route.canShutDown(shutdown))
        precondition(route.canShutDown(route.generation))
        print("Stale stops and shutdowns rejected. Current teardown accepted.")
    }
}
