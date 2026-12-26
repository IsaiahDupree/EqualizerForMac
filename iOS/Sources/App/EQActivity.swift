/// One sample, even a nonzero one, may be left over from before a pause.
struct EQActivity {
    enum Status { case checking, processing, stalled }
    private var previous: UInt64?
    private var idleSamples = 0

    mutating func observe(_ count: UInt64?) -> Status {
        defer { previous = count }
        if let count, let previous, count > previous {
            idleSamples = 0
            return .processing
        }
        idleSamples += 1
        return idleSamples >= 5 ? .stalled : .checking
    }
}
