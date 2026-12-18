import Foundation

public struct PreviewTimer: Sendable, Equatable {
    public let duration: TimeInterval
    private let start: Date
    private var pausedTotal: TimeInterval = 0
    private var pausedAt: Date?

    public init(duration: TimeInterval, start: Date) {
        self.duration = duration
        self.start = start
    }

    public mutating func setPaused(_ paused: Bool, at time: Date) {
        if paused, pausedAt == nil {
            pausedAt = time
        } else if !paused, let pausedAt {
            pausedTotal += time.timeIntervalSince(pausedAt)
            self.pausedAt = nil
        }
    }

    public func remaining(at time: Date) -> TimeInterval {
        let elapsed = (pausedAt ?? time).timeIntervalSince(start) - pausedTotal
        return duration - elapsed
    }

    public func fraction(at time: Date) -> Double {
        guard duration > 0 else { return 0 }
        return min(1, max(0, remaining(at: time) / duration))
    }

    public func isExpired(at time: Date) -> Bool {
        remaining(at: time) <= 0
    }
}
