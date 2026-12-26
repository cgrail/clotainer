import XCTest
@testable import WorkspaceCore

final class CommitGraphTests: XCTestCase {
    private typealias Line = CommitGraph.Line

    private func graph(_ commits: [(String, [String])]) -> CommitGraph {
        CommitGraph(commits.map { Commit(hash: $0.0, shortHash: $0.0, author: "Ada", date: .now, subject: "", refs: [], parents: $0.1) })
    }

    func testABranchWithoutMergesIsOneLine() {
        let graph = graph([("b", ["a"]), ("a", [])])
        XCTAssertEqual(graph.laneCount, 1)
        XCTAssertEqual(graph.rows["b"], .plain)
        XCTAssertEqual(graph.rows["a"], CommitGraph.Row(node: Line(lane: 0, color: 0), above: [Line(lane: 0, color: 0)]))
        XCTAssertEqual(CommitGraph([]).rows, [:])
    }

    func testAMergedBranchHasItsOwnLane() {
        // m merges f. Both f and b start at a.
        let graph = graph([("m", ["b", "f"]), ("f", ["a"]), ("b", ["a"]), ("a", [])])
        let main = Line(lane: 0, color: 0), feature = Line(lane: 1, color: 1)
        XCTAssertEqual(graph.laneCount, 2)
        XCTAssertEqual(graph.rows["m"], CommitGraph.Row(node: main, above: [main], below: [main, feature]))
        XCTAssertEqual(graph.rows["f"], CommitGraph.Row(node: feature, passing: [main], above: [feature], below: [feature]))
        XCTAssertEqual(graph.rows["b"], CommitGraph.Row(node: main, passing: [feature], above: [main], below: [main]))
        XCTAssertEqual(graph.rows["a"], CommitGraph.Row(node: main, above: [main, feature]))
    }

    func testTheNextBranchUsesTheFreeLaneWithANewColor() {
        let graph = graph([("n", ["m", "g"]), ("g", ["m"]), ("m", ["a", "f"]), ("f", ["a"]), ("a", [])])
        XCTAssertEqual(graph.laneCount, 2)
        XCTAssertEqual(graph.rows["g"]?.node, Line(lane: 1, color: 1))
        XCTAssertEqual(graph.rows["f"]?.node, Line(lane: 1, color: 2))
    }

    func testAMergeOfALineThatShowsGoesToThatLine() {
        // n and m both merge f.
        let graph = graph([("n", ["m", "f"]), ("m", ["a", "f"]), ("f", ["a"]), ("a", [])])
        XCTAssertEqual(graph.laneCount, 2)
        XCTAssertEqual(graph.rows["m"]?.below, [Line(lane: 0, color: 0), Line(lane: 1, color: 1)])
    }

    func testAParentAboveItsChildGetsNoEndlessLine() {
        let graph = graph([("c", ["b"]), ("a", []), ("b", ["a"])])
        XCTAssertEqual(graph.rows["a"]?.node, Line(lane: 1, color: 1))
        XCTAssertEqual(graph.rows["b"]?.below, [])
    }
}
