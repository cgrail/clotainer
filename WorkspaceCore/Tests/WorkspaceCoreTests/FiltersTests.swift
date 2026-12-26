import XCTest
@testable import WorkspaceCore

final class FiltersTests: XCTestCase {
    private func target(_ name: String, branch: String?) -> EditorTarget {
        EditorTarget(path: "/ws/" + name, name: name, branch: branch, kind: .worktree, projectPath: "/ws/app")
    }

    func testFindsTargetsByProjectFolderOrBranch() {
        let main = EditorTarget(path: "/ws/app", name: "app", branch: "main", kind: .mainCheckout, projectPath: "/ws/app")
        let login = target("app-login", branch: "feature/Login")
        let fix = target("app-fix", branch: nil)
        let project = Project(name: "app", path: "/ws/app", mainCheckout: main, worktrees: [login, fix])

        XCTAssertEqual(project.targets(matching: ""), [main, login, fix])
        XCTAssertEqual(project.targets(matching: "APP"), [main, login, fix])
        XCTAssertEqual(project.targets(matching: "login "), [login])
        XCTAssertEqual(project.targets(matching: "fix"), [fix])
        XCTAssertEqual(project.targets(matching: "main"), [main])
        XCTAssertEqual(project.targets(matching: "zzz"), [])
    }

    func testFindsCommitsByMessageOrIDStart() {
        let commit = Commit(hash: "abc123", shortHash: "abc123", author: "Ada", date: Date(), subject: "Fix the Café menu", refs: [])

        XCTAssertTrue(commit.matches(""))
        XCTAssertTrue(commit.matches("cafe"))
        XCTAssertTrue(commit.matches("ABC1"))
        XCTAssertFalse(commit.matches("123"))
        XCTAssertFalse(commit.matches("Ada"))
    }

    func testFindsPullRequestsByNumberTitleAuthorOrBranch() {
        let pullRequest = PullRequest(number: 123, title: "Fix the Café menu", createdAt: .now, url: URL(string: "https://github.com")!,
                                      headRefName: "menu-colors", author: .init(login: "ada"))

        for filter in ["", "12", "#12 ", "cafe", "ADA", "colors"] { XCTAssertTrue(pullRequest.matches(filter), filter) }
        for filter in ["23", "#3", "login"] { XCTAssertFalse(pullRequest.matches(filter), filter) }
    }

    func testShowsTheKnownPullRequestsBeforeTheOnesFromGitHub() {
        func pullRequest(_ number: Int, _ title: String, by author: String = "ada") -> PullRequest {
            PullRequest(number: number, title: title, createdAt: .distantPast, url: URL(string: "https://github.com")!,
                        headRefName: "branch", author: .init(login: author))
        }
        let menu = pullRequest(9, "Fix the menu"), login = pullRequest(8, "Add login"), old = pullRequest(2, "Old menu")

        XCTAssertEqual(PullRequest.matching("menu", in: [menu, login], found: [old, menu]), [menu, old])
        XCTAssertEqual(PullRequest.matching("", in: [menu, login], found: []), [menu, login])

        let other = pullRequest(7, "Another menu", by: "Bob")
        XCTAssertEqual(PullRequest.matching("menu", author: "Bob", in: [menu, other], found: []), [other])
        XCTAssertEqual(PullRequest.matching("", author: PullRequest.me, in: [menu, other], found: [menu]), [menu])
        XCTAssertEqual(PullRequest.authors(of: [other, menu, login]), ["ada", "Bob"])
    }

    func testReadsThePullRequestNumberInAFilter() {
        XCTAssertEqual(["12", " #12 ", "0", "-3", "12a", "#", ""].map(PullRequest.number), [12, 12, nil, nil, nil, nil, nil])
    }

    func testFindsBranchesByAPartOfTheName() {
        let branches = ["feature/Login", "main"]

        XCTAssertEqual(BranchFilter.branches(branches, matching: " "), branches)
        XCTAssertEqual(BranchFilter.branches(branches, matching: "login"), ["feature/Login"])
        XCTAssertEqual(BranchFilter.branches(branches, matching: "zzz"), [])
    }

    func testTheSidebarShowsTheNumberOfChangedFiles() {
        XCTAssertNil(WorkingChanges.badge(count: nil))
        XCTAssertNil(WorkingChanges.badge(count: 0))
        XCTAssertEqual(WorkingChanges.badge(count: 7), "7")
        XCTAssertEqual(WorkingChanges.badge(count: 100), "99+")
    }

    func testFindGoesToHistoryWhileGitShowsAndTheSidebarHasNoFocus() {
        XCTAssertEqual(FindTarget.of(sidebarFocused: false, shownView: .history), .history)
        XCTAssertEqual(FindTarget.of(sidebarFocused: true, shownView: .history), .sidebar)
        XCTAssertEqual(FindTarget.of(sidebarFocused: false, shownView: .overview), .sidebar)
        XCTAssertEqual(FindTarget.of(sidebarFocused: false, shownView: nil), .sidebar)
    }
}
