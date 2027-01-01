import XCTest
@testable import WorkspaceCore

final class NavigationHistoryTests: XCTestCase {
    private let all: (String) -> Bool = { _ in true }

    func testBackAndForwardShowTheVisitedPlaces() {
        var history = visited("home", "a", "a", "b")
        XCTAssertEqual(history.goBack(where: all), "a")
        history.visit("a") // The view reports the place that Back shows.
        XCTAssertEqual(history.goBack(where: all), "home")
        XCTAssertNil(history.goBack(where: all))
        XCTAssertFalse(history.canGoBack(where: all))
        XCTAssertEqual(history.goForward(where: all), "a")
        XCTAssertEqual(history.goForward(where: all), "b")
        XCTAssertFalse(history.canGoForward(where: all))
    }

    func testANewPlaceEndsTheWayForward() {
        var history = visited("home", "a")
        _ = history.goBack(where: all)
        XCTAssertTrue(history.canGoForward(where: all))
        history.visit("b")
        XCTAssertFalse(history.canGoForward(where: all))
        XCTAssertEqual(history.goBack(where: all), "home")
    }

    func testBackLeavesOutPlacesThatAreGone() {
        var history = visited("home", "gone", "home")
        let exists = { $0 != "gone" }
        XCTAssertFalse(history.canGoBack(where: exists), "The place before the gone one is the place that shows")
        history.visit("a")
        history.visit("gone")
        XCTAssertEqual(history.goBack(where: exists), "a")
        XCTAssertFalse(history.canGoForward(where: exists))
    }

    func testTheHistoryKeepsTheLast100Places() {
        var history = visited()
        for place in 0...200 { history.visit("\(place)") }
        var count = 0
        while history.goBack(where: all) != nil { count += 1 }
        XCTAssertEqual(count, 100)
    }

    private func visited(_ places: String...) -> NavigationHistory<String> {
        var history = NavigationHistory<String>()
        for place in places { history.visit(place) }
        return history
    }
}
