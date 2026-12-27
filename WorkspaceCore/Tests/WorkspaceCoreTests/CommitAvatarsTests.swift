import XCTest
@testable import WorkspaceCore

final class CommitAvatarsTests: XCTestCase {
    func testReadsTheAccountFromAHiddenEmail() {
        XCTAssertEqual(CommitAvatars.url(email: "123+ada@users.noreply.github.com")?.absoluteString, "https://avatars.githubusercontent.com/u/123?s=64")
        XCTAssertEqual(CommitAvatars.url(email: "ada-l@users.noreply.github.com")?.absoluteString, "https://github.com/ada-l.png?size=64")
        XCTAssertNil(CommitAvatars.url(email: "ada@example.com"))
        XCTAssertNil(CommitAvatars.url(email: "../x@users.noreply.github.com"))
        XCTAssertEqual(CommitAvatars.url(login: "ada-l")?.absoluteString, "https://github.com/ada-l.png?size=64")
        XCTAssertNil(CommitAvatars.url(login: "../x"))
    }

    func testAsksGitHubForTheOtherAuthors() async throws {
        let runner = FakeRunner()
        runner.on(["gh"], output: #"{"ada@example.com":"https://avatars.githubusercontent.com/u/1?v=4&s=64"}"#)
        let remote = try XCTUnwrap(ProjectRemote(address: "git@github.com:cgrail/code-grail.git"))

        let avatars = await CommitAvatars(runner: runner).load(of: remote)

        XCTAssertEqual(avatars["ada@example.com"]?.host, "avatars.githubusercontent.com")
        XCTAssertEqual(Array(runner.calls[0].prefix(3)), ["gh", "api", "repos/cgrail/code-grail/commits?per_page=100"])
    }

    func testAsksNobodyAboutOtherHostsAndIgnoresErrors() async throws {
        let runner = FakeRunner()
        runner.on(["gh"], status: 1, errorOutput: "offline")
        let codeberg = try XCTUnwrap(ProjectRemote(address: "https://codeberg.org/a/b.git"))
        let gitHub = try XCTUnwrap(ProjectRemote(address: "https://github.com/a/b.git"))

        let other = await CommitAvatars(runner: runner).load(of: codeberg)
        XCTAssertEqual(other, [:])
        XCTAssertEqual(runner.calls, [])
        let failed = await CommitAvatars(runner: runner).load(of: gitHub)
        XCTAssertEqual(failed, [:])
    }
}
