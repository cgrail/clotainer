import XCTest
@testable import WorkspaceCore

final class GitHubProjectsTests: XCTestCase {
    private let repository = GitHubRepository(name: "clotainer", nameWithOwner: "cgrail/clotainer",
                                              description: "Worktree workspace app", isPrivate: true)

    func testOwnersAreTheAccountThenItsOrganizations() async throws {
        let runner = FakeRunner()
        runner.on(["gh", "api", "user", "--jq"], output: "cgrail\tChristian Grail\n")
        runner.on(["gh", "api", "user/orgs"], output: "grails-team\ncgrail\n\nopen-tools\n")

        let owners = try await GitHubProjects(runner: runner).owners()

        XCTAssertEqual(owners.map(\.title), ["Christian Grail (cgrail)", "grails-team", "open-tools"])
    }

    func testOwnersOfAllHostsLeaveOutAHostThatDoesNotAnswer() async throws {
        let runner = FakeRunner()
        runner.on(["gh", "auth", "status"], status: 1, errorOutput: """
        git.example
          ✓ Logged in to git.example account chris (keyring)
        github.com
          ✓ Logged in to github.com account cgrail (keyring)
        offline.example
          X Timeout trying to log in to offline.example account chris (keyring)
        """)
        let user = ["gh", "api", "user", "--jq", #".login + "\t" + (.name // "")"#, "--hostname"]
        runner.on(user + ["github.com"], output: "cgrail\t\n")
        runner.on(user + ["git.example"], output: "chris\tChristian\n")
        runner.on(user + ["offline.example"], status: 1, errorOutput: "no such host")

        let owners = try await GitHubProjects(runner: runner).ownersOnAllHosts()

        XCTAssertEqual(owners.map(\.title), ["cgrail", "Christian (chris) on git.example"])
        XCTAssertEqual(owners.map(\.id), ["github.com/cgrail", "git.example/chris"])
    }

    func testOwnersOfAllHostsGiveTheErrorWithoutASignIn() async {
        let runner = FakeRunner()
        runner.on(["gh"], status: 1, errorOutput: "You are not logged into any GitHub hosts.")
        do {
            _ = try await GitHubProjects(runner: runner).ownersOnAllHosts()
            XCTFail("no error")
        } catch {
            XCTAssertTrue(error.localizedDescription.contains("not logged into"))
        }
    }

    func testRepositoryOfAnotherSignInHostIsListedAndClonedWithGh() async throws {
        let runner = FakeRunner()
        runner.on(["env", "GH_HOST=git.example", "gh", "repo", "list", "team"], output: """
        [{"description":"","isArchived":false,"isPrivate":true,"name":"app","nameWithOwner":"team/app"}]
        """)
        runner.on(["gh", "auth", "status"], output: "git.example\n  ✓ Logged in to git.example account chris (keyring)\n")
        let projects = GitHubProjects(runner: runner)

        let repositories = try await projects.repositories(of: GitHubOwner(host: "git.example", login: "team", name: nil))
        XCTAssertEqual(repositories.map(\.nameWithOwner), ["git.example/team/app"])
        XCTAssertTrue(repositories[0].isPrivate)
        try await projects.clone(repositories[0], rootPath: "/ws", folderExists: { _ in false })

        XCTAssertEqual(runner.calls.last, ["gh", "repo", "clone", "https://git.example/team/app", "/ws/app", "--", "--progress"])
    }

    func testRepositoriesComeFromTheJSONOfGh() async throws {
        let runner = FakeRunner()
        runner.on(["gh", "repo", "list"], output: """
        [{"description":"Worktree workspace app","isArchived":false,"isPrivate":true,\
        "name":"clotainer","nameWithOwner":"cgrail/clotainer"},
         {"description":"","isArchived":true,"isPrivate":false,"name":"old","nameWithOwner":"cgrail/old"}]
        """)

        let repositories = try await GitHubProjects(runner: runner).repositories(of: GitHubOwner(host: "github.com", login: "cgrail", name: nil))

        XCTAssertEqual(runner.calls.last, ["gh", "repo", "list", "cgrail", "--limit", "1000",
                                           "--json", "name,nameWithOwner,description,isPrivate,isArchived"])
        XCTAssertEqual(repositories.map(\.nameWithOwner), ["cgrail/clotainer", "cgrail/old"])
        XCTAssertEqual(repositories[0], repository)
        XCTAssertTrue(repositories[1].isArchived)
    }

    func testRecentRepositoriesComeFromTheContributionsWithPushTimes() async throws {
        let runner = FakeRunner()
        runner.on(["gh", "api", "graphql"], output: """
        [{"description":null,"isArchived":false,"isPrivate":false,"name":"kigo",\
        "nameWithOwner":"cgrail/kigo","pushedAt":"2026-12-12T09:35:38Z"}]
        """)

        let repositories = try await GitHubProjects(runner: runner).recentRepositories()

        XCTAssertEqual(repositories, [GitHubRepository(name: "kigo", nameWithOwner: "cgrail/kigo",
                                                       pushedAt: Date(timeIntervalSince1970: 1_797_068_138))])
        XCTAssertTrue(runner.calls[0].contains { $0.contains("includeUserRepositories: true") })
    }

    func testNewestLeavesOutClonedAndArchivedRepositories() {
        func repository(_ name: String, day: Double, archived: Bool = false) -> GitHubRepository {
            GitHubRepository(name: name, nameWithOwner: "me/" + name, isArchived: archived,
                             pushedAt: Date(timeIntervalSince1970: day * 86_400))
        }
        let repositories = [repository("a", day: 1), repository("cloned", day: 9), repository("old", day: 8, archived: true),
                            repository("b", day: 5), repository("c", day: 3), repository("d", day: 2)]

        let newest = GitHubProjects.newest(repositories, notIn: ["/ws/cloned"], rootPath: "/ws")

        XCTAssertEqual(newest.map(\.name), ["b", "c", "d"])
    }

    func testNotClonedLeavesOutTheRepositoriesOfTheProjects() {
        let other = GitHubRepository(name: "other", nameWithOwner: "me/other")
        let all = [repository, other]

        XCTAssertEqual(GitHubProjects.notCloned(all, projectPaths: ["/ws/clotainer", "/ws/app"], rootPath: "/ws"), [other])
    }

    func testFilterMatchesNameOrDescriptionWithoutCase() {
        let other = GitHubRepository(name: "notes", nameWithOwner: "cgrail/notes")
        let all = [repository, other]

        XCTAssertEqual(GitHubProjects.filter(all, matching: " "), all)
        XCTAssertEqual(GitHubProjects.filter(all, matching: "GRAIL/NO"), [other])
        XCTAssertEqual(GitHubProjects.filter(all, matching: "workspace"), [repository])
        XCTAssertEqual(GitHubProjects.filter(all, matching: "zzz"), [])
    }

    func testCloneGoesIntoTheWorkspaceFolderAndGivesTheProgress() async throws {
        let runner = FakeRunner()
        runner.on(["gh", "repo", "clone"], errorOutput: "Receiving objects:  45% (9/20)\r")
        let output = OutputRecorder()

        let path = try await GitHubProjects(runner: runner).clone(repository, rootPath: "/ws", folderExists: { _ in false },
                                                                  onOutput: { output.append($0) })

        XCTAssertEqual(path, "/ws/clotainer")
        XCTAssertEqual(runner.calls, [["gh", "repo", "clone", "cgrail/clotainer", "/ws/clotainer", "--", "--progress"]])
        XCTAssertEqual(output.text, "Receiving objects:  45% (9/20)\r")
    }

    func testCloneFromAnotherHostUsesGitWithoutTheGitHubSignIn() async throws {
        let runner = FakeRunner()
        runner.on(["gh", "auth", "status"], output: "github.com\n  ✓ Logged in to github.com account cgrail (keyring)\n")
        let linux = GitHubRepository(name: "linux", nameWithOwner: "git.example/os/linux", address: "https://git.example/os/linux.git")
        let projects = GitHubProjects(runner: runner)
        try await projects.clone(linux, rootPath: "/ws", folderExists: { _ in false })
        XCTAssertEqual(runner.calls.last, ["git"] + HostGit.arguments(in: "/ws", [
            "clone", "--progress", "--", "https://git.example/os/linux.git", "/ws/linux"]))

        runner.on(["git"], status: 128, errorOutput: "fatal: repository not found")
        do {
            try await projects.clone(linux, rootPath: "/ws", folderExists: { _ in false })
            XCTFail("no error")
        } catch {
            XCTAssertEqual(error.localizedDescription, "git clone failed with status 128: fatal: repository not found")
        }
    }

    func testCloneWithoutGitLFSSaysHowToInstallIt() async {
        let runner = FakeRunner()
        runner.on(["gh", "repo", "clone"], status: 1,
                  errorOutput: "git-lfs filter-process: git-lfs: command not found\nfatal: the remote end hung up unexpectedly")

        await assertThrows(.gitLFSMissing("/ws/clotainer")) {
            try await GitHubProjects(runner: runner).clone(self.repository, rootPath: "/ws", folderExists: { _ in false })
        }
        XCTAssertTrue(GitHubProjectsError.gitLFSMissing("/ws/x").localizedDescription.contains("brew install git-lfs"))
    }

    func testCloneRefusesAnExistingFolderAndTheWorktreesName() async {
        let runner = FakeRunner()
        let projects = GitHubProjects(runner: runner)
        let worktrees = GitHubRepository(name: "worktrees", nameWithOwner: "cgrail/worktrees")

        await assertThrows(.folderExists("/ws/clotainer")) {
            try await projects.clone(self.repository, rootPath: "/ws", folderExists: { _ in true })
        }
        await assertThrows(.reservedName("worktrees")) {
            try await projects.clone(worktrees, rootPath: "/ws", folderExists: { _ in false })
        }
        XCTAssertTrue(runner.calls.isEmpty)
    }

    func testMissingGhGivesInstallHelp() async {
        let runner = FakeRunner()
        runner.on(["gh"], status: 127, errorOutput: "env: gh: No such file or directory")

        await assertThrows(.notInstalled) { _ = try await GitHubProjects(runner: runner).ownersOnAllHosts() }
        XCTAssertTrue(GitHubProjectsError.notInstalled.localizedDescription.contains("brew install gh"))
    }

    func testGhErrorKeepsItsText() async {
        let runner = FakeRunner()
        runner.on(["gh"], status: 4, errorOutput: "To get started with GitHub CLI, please run:  gh auth login")

        do {
            _ = try await GitHubProjects(runner: runner).repositories(of: GitHubOwner(host: "github.com", login: "cgrail", name: nil))
            XCTFail("Expected an error")
        } catch {
            XCTAssertTrue(error.localizedDescription.hasPrefix("gh repo list failed with status 4"))
            XCTAssertTrue(error.localizedDescription.contains("gh auth login"))
        }
    }

    func testErrorTexts() {
        XCTAssertEqual(GitHubProjectsError.folderExists("/ws/x").localizedDescription, "The folder /ws/x already exists.")
        XCTAssertTrue(GitHubProjectsError.reservedName("worktrees").localizedDescription.contains("\"worktrees\""))
    }

    private final class OutputRecorder: @unchecked Sendable {
        private let lock = NSLock()
        private var parts: [String] = []
        var text: String { lock.lock(); defer { lock.unlock() }; return parts.joined() }
        func append(_ part: String) { lock.lock(); defer { lock.unlock() }; parts.append(part) }
    }

    private func assertThrows(_ expected: GitHubProjectsError, _ body: () async throws -> Void,
                              file: StaticString = #filePath, line: UInt = #line) async {
        do {
            try await body()
            XCTFail("Expected \(expected)", file: file, line: line)
        } catch {
            XCTAssertEqual(error as? GitHubProjectsError, expected, file: file, line: line)
        }
    }

    func testSignInTokenOfGitHub() async {
        let runner = FakeRunner()
        runner.on(["gh", "auth", "token", "--hostname", "github.com"], output: "gho_abc\n")
        let token = await GitHubProjects(runner: runner).signInToken()
        XCTAssertEqual(token, "gho_abc")
    }

    func testProfileNameOfTheSignIn() async {
        for (output, expected) in [("Christian Grail\n", "Christian Grail"), ("\n", nil)] {
            let runner = FakeRunner()
            runner.on(["gh", "api", "user", "--hostname", "github.com"], output: output)
            let name = await GitHubProjects(runner: runner).profileName()
            XCTAssertEqual(name, expected)
        }
    }

    func testNoSignInTokenWhenNotSignedIn() async {
        let runner = FakeRunner()
        runner.on(["gh"], status: 1, errorOutput: "not logged in")
        let token = await GitHubProjects(runner: runner).signInToken()
        XCTAssertNil(token)
    }
}
