public struct DoubleTap {
    public enum Event {
        case press, release, interrupt
    }

    private enum State {
        case idle
        case pressed(at: Double, isSecondTap: Bool)
        case tapped(at: Double)
    }

    private var state = State.idle

    public init() {}

    public mutating func receive(_ event: Event, at timestamp: Double) -> Bool {
        switch event {
        case .press:
            if case .pressed = state { return false }
            var isSecondTap = false
            if case .tapped(let firstRelease) = state {
                isSecondTap = (0...0.55).contains(timestamp - firstRelease)
            }
            state = .pressed(at: timestamp, isSecondTap: isSecondTap)
        case .release:
            guard case .pressed(let start, let isSecondTap) = state,
                  (0...0.32).contains(timestamp - start) else {
                state = .idle
                return false
            }
            state = isSecondTap ? .idle : .tapped(at: timestamp)
            return isSecondTap
        case .interrupt:
            state = .idle
        }
        return false
    }
}
