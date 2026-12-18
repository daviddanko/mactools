public struct PresentationGate: Sendable {
    private var counter = 0
    private var current: Int?

    public init() {}

    public mutating func begin() -> Int {
        counter += 1
        current = counter
        return counter
    }

    public func isCurrent(_ id: Int) -> Bool {
        current == id
    }

    public mutating func end() {
        current = nil
    }
}
