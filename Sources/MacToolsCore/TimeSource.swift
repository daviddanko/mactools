import Foundation

public protocol TimeSource: Sendable {
    var now: Date { get }
}

public struct SystemTimeSource: TimeSource {
    public init() {}

    public var now: Date { Date() }
}

public struct FixedTimeSource: TimeSource {
    public var now: Date

    public init(now: Date) {
        self.now = now
    }
}
