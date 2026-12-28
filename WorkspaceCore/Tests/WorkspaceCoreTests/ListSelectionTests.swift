import XCTest
@testable import WorkspaceCore

final class ListSelectionTests: XCTestCase {
    func testMovesAndStopsAtTheEnds() {
        let ids = ["a", "b", "c"]
        XCTAssertEqual(ListSelection.move(from: "b", by: 1, in: ids), "c")
        XCTAssertEqual(ListSelection.move(from: "b", by: -1, in: ids), "a")
        XCTAssertEqual(ListSelection.move(from: "c", by: 1, in: ids), "c")
        XCTAssertEqual(ListSelection.move(from: "a", by: -1, in: ids), "a")
        XCTAssertEqual(ListSelection.move(from: "changes", by: 1, in: ids), "a")
        XCTAssertNil(ListSelection.move(from: "a", by: 1, in: []))
    }

    func testMovesUpToTheItemAboveTheList() {
        let ids = ["a", "b"]
        XCTAssertEqual(ListSelection.move(from: "a", by: -1, in: ids, above: "changes"), "changes")
        XCTAssertEqual(ListSelection.move(from: "changes", by: -1, in: ids, above: "changes"), "changes")
        XCTAssertEqual(ListSelection.move(from: "changes", by: 1, in: ids, above: "changes"), "a")
        XCTAssertEqual(ListSelection.move(from: "gone", by: 1, in: ids, above: "changes"), "a")
    }

    func testSelectsTheItemAboveTheListFirst() {
        func keep(_ selected: String?, _ hasAbove: Bool?) -> String? {
            ListSelection.keep(selected, in: ["a", "b"], above: "changes", hasAbove: hasAbove)
        }
        XCTAssertNil(keep(nil, nil))
        XCTAssertEqual(keep(nil, true), "changes")
        XCTAssertEqual(keep(nil, false), "a")
        XCTAssertEqual(keep("b", true), "b")
        XCTAssertEqual(keep("changes", true), "changes")
        XCTAssertEqual(keep("changes", false), "a")
        XCTAssertEqual(keep("gone", true), "a")
    }

    func testAfterRemovingSelectsTheNextRowThenTheRowBefore() {
        let ids = ["a", "b", "c"]

        XCTAssertEqual(ListSelection.afterRemoving("b", from: ids, selected: "b"), "c")
        XCTAssertEqual(ListSelection.afterRemoving("c", from: ids, selected: "c"), "b")
        XCTAssertEqual(ListSelection.afterRemoving("a", from: ids, selected: "c"), "c")
        XCTAssertNil(ListSelection.afterRemoving("a", from: ["a"], selected: "a"))
    }
}
