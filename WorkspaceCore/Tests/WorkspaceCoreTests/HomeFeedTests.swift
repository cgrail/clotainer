import XCTest
@testable import WorkspaceCore

final class HomeFeedTests: XCTestCase {
    private let path = "/ws/project1"

    private func git(_ command: [String]) -> [String] {
        ["git"] + HostGit.arguments(in: path, command)
    }

    func testCommitsComeFromTheMainBranch() async {
        let runner = FakeRunner()
        runner.on(git(["symbolic-ref"]), output: "origin/trunk\n")
        _ = await HomeFeed(runner: runner).commits(of: path)
        XCTAssertEqual(runner.calls.last?.suffix(2).last, "origin/trunk")
        XCTAssertTrue(runner.calls.last?.contains("--max-count=3") == true)
    }

    func testBranchesSkipOriginHeadAndTheMainBranch() async {
        let s = GitHistory.separator
        let runner = FakeRunner()
        runner.on(git(["symbolic-ref"]), output: "origin/main\n")
        runner.on(git(["for-each-ref"]), output: [
            "origin\(s)1700000300\(s)Ann\(s)a@b.c", "origin/main\(s)1700000200\(s)Ann\(s)a@b.c", "origin/feature1\(s)1700000100\(s)Bob\(s)bob@b.c",
        ].joined(separator: "\n") + "\n")
        let branches = await HomeFeed(runner: runner).branches(of: path)
        XCTAssertEqual(branches, [RecentChange(projectPath: path, title: "feature1",
                                               date: Date(timeIntervalSince1970: 1_700_000_100), kind: .branch,
                                               author: "Bob", email: "bob@b.c")])
    }

    func testPullRequestsComeFromTheGitHubRepositoryOfOrigin() async {
        let runner = FakeRunner()
        runner.on(git(["config"]), output: "git@github.com:me/project1.git\n")
        runner.on(["gh"], output: #"[{"number":12,"title":"Add login","createdAt":"2026-12-18T10:00:00Z","url":"https://github.com/me/project1/pull/12","headRefName":"login","author":{"login":"ann"}},{"number":11,"title":"Update","createdAt":"2026-12-17T10:00:00Z","url":"https://github.com/me/project1/pull/11","headRefName":"up","author":{"login":"app/dependabot"}}]"#)
        let pullRequests = await HomeFeed(runner: runner).pullRequests(of: path)
        XCTAssertEqual(pullRequests.map(\.title), ["Add login", "Update"])
        XCTAssertEqual(pullRequests.map(\.author), ["ann", "dependabot"])
        XCTAssertEqual(pullRequests.first?.kind, .pullRequest(number: 12, url: URL(string: "https://github.com/me/project1/pull/12")!))
        XCTAssertEqual(runner.calls.last, ["gh", "pr", "list", "--repo", "me/project1", "--limit", "5",
                                           "--json", "number,title,createdAt,url,headRefName,author"])
    }

    func testSearchesPullRequestsByNumberOrTextUnderTheNameOfNow() async {
        let runner = FakeRunner()
        let json = #"{"number":12,"title":"Add login","createdAt":"2026-12-18T10:00:00Z","url":"https://github.com/new/project1/pull/12","headRefName":"login","author":{"login":"ann"}}"#
        runner.on(git(["config"]), output: "git@github.com:old/project1.git\n")
        runner.on(["gh", "pr", "view"], output: json)
        runner.on(["gh", "repo", "view"], output: "new/project1\n")
        runner.on(["gh", "pr", "list"], output: "[\(json)]")
        let feed = HomeFeed(runner: runner)

        let byNumber = await feed.searchPullRequests(of: path, filter: "#12")
        XCTAssertEqual(byNumber.map(\.number), [12])
        XCTAssertEqual(Array(runner.calls.last?.prefix(6) ?? []), ["gh", "pr", "view", "12", "--repo", "old/project1"])

        let byText = await feed.searchPullRequests(of: path, filter: "login")
        XCTAssertEqual(byText.map(\.number), [12])
        XCTAssertEqual(Array(runner.calls.last?.prefix(9) ?? []),
                       ["gh", "pr", "list", "--repo", "new/project1", "--limit", "50", "--search", "login"])

        _ = await feed.searchPullRequests(of: path, filter: "login", author: PullRequest.me)
        XCTAssertTrue(runner.calls.last?.contains("author:@me login") == true)
    }

    func testPullRequestSearchFindsNothingWithoutGitHub() async {
        let runner = FakeRunner()
        runner.on(git(["config"]), output: "https://gitlab.com/me/project1.git\n")
        let found = await HomeFeed(runner: runner).searchPullRequests(of: path, filter: "login")
        XCTAssertEqual(found, [])
        XCTAssertEqual(runner.calls.count, 1)
    }

    func testTheShortTimeShowsMoreForANewerCommit() throws {
        func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int) throws -> Date {
            try XCTUnwrap(Calendar.current.date(from: DateComponents(year: year, month: month, day: day, hour: hour)))
        }
        let now = try date(2026, 12, 26, 20)
        let today = try date(2026, 12, 26, 9), thisYear = try date(2026, 3, 4, 9), older = try date(2024, 3, 4, 9)

        XCTAssertEqual(Age.shortText(of: today, now: now), today.formatted(date: .omitted, time: .shortened))
        XCTAssertEqual(Age.shortText(of: thisYear, now: now), thisYear.formatted(.dateTime.day().month(.abbreviated)))
        XCTAssertEqual(Age.shortText(of: older, now: now), older.formatted(.dateTime.month(.abbreviated).year()))
    }

    func testPullRequestsWithAWorktreeAreLeftOut() {
        func pullRequest(_ number: Int, branch: String) -> PullRequest {
            PullRequest(number: number, title: "t", createdAt: .now, url: URL(string: "https://github.com")!,
                        headRefName: branch, author: .init(login: "ann"))
        }
        let pullRequests = [pullRequest(1, branch: "a"), pullRequest(2, branch: "b"), pullRequest(3, branch: "c")]

        let open = HomeFeed.notCheckedOut(pullRequests, branches: ["main", "pr-1", nil, "c"])

        XCTAssertEqual(open.map(\.number), [2])
    }

    func testGitHubRepositoryFromHTTPSAndSSHOnly() {
        XCTAssertEqual(HomeFeed.gitHubRepository(remoteURL: "https://github.com/me/project1.git\n"), "me/project1")
        XCTAssertEqual(HomeFeed.gitHubRepository(remoteURL: "https://github.com/me/project1"), "me/project1")
        XCTAssertEqual(HomeFeed.gitHubRepository(remoteURL: "git@github.com:me/project1.git"), "me/project1")
        XCTAssertNil(HomeFeed.gitHubRepository(remoteURL: "https://gitlab.com/me/project1.git"))
    }

    func testNewestSortsAllProjectsByDate() {
        let old = RecentChange(projectPath: "/a", title: "old", date: Date(timeIntervalSince1970: 1), kind: .branch)
        let new = RecentChange(projectPath: "/b", title: "new", date: Date(timeIntervalSince1970: 2), kind: .branch)
        XCTAssertEqual(HomeFeed.newest([old, new], limit: 1), [new])
    }

    func testAgeIsJustNowForTheLastMinute() {
        let now = Date()
        XCTAssertEqual(Age.text(of: now.addingTimeInterval(-30), now: now), "just now")
        XCTAssertNotEqual(Age.text(of: now.addingTimeInterval(-7200), now: now), "just now")
    }
}
