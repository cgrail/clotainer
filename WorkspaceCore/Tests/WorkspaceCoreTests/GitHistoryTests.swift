import XCTest
@testable import WorkspaceCore

final class GitHistoryTests: XCTestCase {
    func testReadsCommitsWithRefs() async throws {
        let s = GitHistory.separator
        let runner = FakeRunner()
        runner.on(["git"], output: [
            ["aaa111", "aaa", "Ada", "1700000000", "Add login, with tests", "HEAD -> main, origin/main, tag: v1",
             "ada@example.com", "bbb222 ccc333",
             "The form checks the password.\n\nCloses #4\n"],
            ["bbb222", "bbb", "Bob", "1690000000", "Initial commit", "", "bob@example.com", "", ""],
            ["broken"],
        ].map { $0.joined(separator: s) + GitHistory.terminator }.joined(separator: "\n") + "\n")

        let commits = try await GitHistory(runner: runner).commits(in: "/ws/p")

        XCTAssertEqual(commits, [
            Commit(hash: "aaa111", shortHash: "aaa", author: "Ada", date: Date(timeIntervalSince1970: 1_700_000_000),
                   subject: "Add login, with tests", refs: ["main", "origin/main", "v1"],
                   body: "The form checks the password.\n\nCloses #4", email: "ada@example.com", parents: ["bbb222", "ccc333"]),
            Commit(hash: "bbb222", shortHash: "bbb", author: "Bob", date: Date(timeIntervalSince1970: 1_690_000_000),
                   subject: "Initial commit", refs: [], email: "bob@example.com", parents: []),
        ])
        XCTAssertEqual(commits.map(\.message), ["Add login, with tests\n\nThe form checks the password.\n\nCloses #4", "Initial commit"])
        XCTAssertEqual(Array(runner.calls[0].prefix(3)), ["git", "-C", "/ws/p"])
        XCTAssertTrue(runner.calls[0].contains("--max-count=200"))
    }

    func testLoadsMoreUntilGitGivesFewerCommits() async throws {
        let runner = FakeRunner()
        _ = try await GitHistory(runner: runner).commits(in: "/ws/p", limit: 2 * GitHistory.pageSize)
        XCTAssertTrue(runner.calls[0].contains("--max-count=400"))
        XCTAssertTrue(GitHistory.hasMore(count: 200, limit: 200))
        XCTAssertFalse(GitHistory.hasMore(count: 350, limit: 400))
    }
}
