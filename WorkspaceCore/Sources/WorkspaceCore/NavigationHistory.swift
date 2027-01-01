/// The places that the user visited, for **Back** and **Forward**, like in a browser.
public struct NavigationHistory<Place: Equatable> {
    private static var limit: Int { 100 }
    private var current: Place?
    /// The newest place is last in both lists.
    private var past: [Place] = []
    private var future: [Place] = []

    public init() {}

    /// Notes the place that shows now. A new place ends the way forward. The place of the last `goBack` or `goForward` is not new.
    public mutating func visit(_ place: Place) {
        guard place != current else { return }
        if let current { past.append(current) }
        past = past.suffix(Self.limit)
        current = place
        future = []
    }

    /// `exists` leaves out places that are gone, like the page of a removed worktree.
    public func canGoBack(where exists: (Place) -> Bool) -> Bool { past.contains { $0 != current && exists($0) } }
    public func canGoForward(where exists: (Place) -> Bool) -> Bool { future.contains { $0 != current && exists($0) } }

    /// The place to show now, or `nil` when there is none.
    public mutating func goBack(where exists: (Place) -> Bool) -> Place? { move(from: \.past, to: \.future, where: exists) }
    public mutating func goForward(where exists: (Place) -> Bool) -> Place? { move(from: \.future, to: \.past, where: exists) }

    private mutating func move(from: WritableKeyPath<Self, [Place]>, to: WritableKeyPath<Self, [Place]>, where exists: (Place) -> Bool) -> Place? {
        guard let index = self[keyPath: from].lastIndex(where: { $0 != current && exists($0) }) else { return nil }
        let place = self[keyPath: from][index]
        self[keyPath: from].removeSubrange(index...)
        if let current { self[keyPath: to].append(current) }
        current = place
        return place
    }
}
