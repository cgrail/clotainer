import XCTest
@testable import WorkspaceCore

/// The merges run the real git in a temporary project, because a fake would not find a conflict.
final class TaskMergeTests: XCTestCase {
    private let runner = GitRunner()
    private let identity = GitIdentity(name: "Me", email: "me@example.com")
    private var root: URL!
    private var main: EditorTarget!

    override func setUpWithError() throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let path = root.appendingPathComponent("app").path
        main = EditorTarget(path: path, name: "app", branch: "main", kind: .mainCheckout, projectPath: path)
        try FileManager.default.createDirectory(atPath: path, withIntermediateDirectories: true)
        try git(path, "init", "-q", "-b", "main")
        try write("one\n", to: path + "/a.txt")
        try write("todo\n", to: path + "/todo.md")
        try commitAll(path, "Start")
    }

    override func tearDown() { try? FileManager.default.removeItem(at: root) }

    func testManyTasksMergeTogetherAndCommitTheirChangesFirst() async throws {
        let first = try worktree("first"), second = try worktree("second")
        try write("first\n", to: first + "/first.txt")
        try commitAll(first, "Add first")
        try write("second\n", to: second + "/second.txt")
        // A change of the user that is not committed stays.
        try write("my todo\n", to: main.path + "/todo.md")

        try await merge([change(first, "Add the first file"), change(second, "Add the second file\nwith details", summary: "It is there.")])
        XCTAssertEqual(read("first.txt"), "first\n")
        XCTAssertEqual(read("second.txt"), "second\n")
        XCTAssertEqual(read("todo.md"), "my todo\n")
        XCTAssertEqual(try git(main.path, "log", "-1", "--format=%s %an"), "Merge: Add the second file Me")
        XCTAssertEqual(try git(second, "log", "-1", "--format=%B"), "Add the second file\n\nIt is there.")
        XCTAssertEqual(try git(main.path, "status", "--porcelain"), "M todo.md")

        let head = try git(main.path, "rev-parse", "HEAD")
        try await merge([change(first, "Add the first file")])
        XCTAssertEqual(try git(main.path, "rev-parse", "HEAD"), head, "main has the task already")
    }

    func testAConflictChangesNothingInMain() async throws {
        let first = try worktree("first"), second = try worktree("second")
        for (path, text) in [(first, "first\n"), (second, "second\n")] { try write(text, to: path + "/a.txt") }
        let head = try git(main.path, "rev-parse", "HEAD")
        await assertThrows(.conflict("Two", files: ["a.txt"])) { try await self.merge([self.change(first, "One"), self.change(second, "Two")]) }
        XCTAssertEqual(try git(main.path, "rev-parse", "HEAD"), head)
        XCTAssertEqual(try git(main.path, "status", "--porcelain"), "")
        XCTAssertEqual(read("a.txt"), "one\n")

        // A merge in the worktree that stopped: its files have the marks of the conflict.
        XCTAssertThrowsError(try git(second, "merge", "--quiet", "first"))
        await assertThrows(.unsolved("Two")) { try await self.merge([self.change(second, "Two")]) }
    }

    func testAPushGetsTheCommitsOfTheRemoteFirst() async throws {
        let remote = root.appendingPathComponent("remote.git").path, other = root.appendingPathComponent("other").path
        try git(root.path, "clone", "-q", "--bare", main.path, remote)
        try git(main.path, "remote", "add", "origin", remote)
        try git(main.path, "fetch", "-q")
        try git(main.path, "branch", "-q", "--set-upstream-to=origin/main")
        try git(root.path, "clone", "-q", remote, other)
        try write("other\n", to: other + "/other.txt")
        try commitAll(other, "Add other")
        try git(other, "push", "-q")
        let task = try worktree("task")
        try write("task\n", to: task + "/task.txt")

        try await merge([change(task, "Add task")], fetches: true)
        XCTAssertEqual(read("other.txt"), "other\n")
        XCTAssertEqual(read("task.txt"), "task\n")
        try await GitSync(runner: runner).push(main, hasUpstream: true)
        XCTAssertEqual(try git(remote, "rev-parse", "main"), try git(main.path, "rev-parse", "HEAD"))
    }

    func testAMergeNeedsABranchAndAWorkingGit() async throws {
        let detached = EditorTarget(path: main.path, name: "app", branch: nil, kind: .mainCheckout, projectPath: main.path)
        await assertThrows(.noBranch) {
            try await TaskMerge(runner: self.runner).run([], into: detached, identity: nil, fetches: false)
        }
        let fake = FakeRunner()
        fake.on(["git", "-C", "/task"] + HostGit.safeOptions + ["rev-parse"], output: "b\n")
        fake.on(["git", "-C", main.path] + HostGit.safeOptions + ["rev-parse"], output: "a\n")
        fake.on(["git", "-C", main.path] + HostGit.safeOptions + ["merge-base"], status: 1)
        fake.on(["git", "-C", main.path] + HostGit.safeOptions + ["merge-tree"], status: 129, errorOutput: "old git")
        do {
            try await TaskMerge(runner: fake).run([change("/task", "One")], into: main, identity: nil, fetches: false)
            XCTFail("An error of git must stop the merge")
        } catch {
            XCTAssertEqual((error as? CommandError)?.result.errorOutput, "old git")
        }
    }

    func testTheTexts() {
        XCTAssertEqual(TaskMerge.title(count: 1, branch: "main", pushes: false), "Merge into main")
        XCTAssertEqual(TaskMerge.title(count: 2, branch: "main", pushes: true), "Merge 2 Tasks into main and Push")
        XCTAssertEqual(change("/a", String(repeating: "a", count: 90)).title.count, 72)
        let files = (1...7).map { "\($0).txt" }
        XCTAssertTrue(TaskMergeError.conflict("One", files: files).localizedDescription.contains("in 1.txt, 2.txt, 3.txt, 4.txt, 5.txt and 2 more."))
        XCTAssertNotEqual(TaskMergeError.noBranch.localizedDescription, TaskMergeError.unsolved("One").localizedDescription)
    }

    func testTheBranchOfATaskSaysWhatMainDoesNotHave() {
        let branch = { TaskBranch(sync: BranchSync(ahead: $0, behind: $1), changedFiles: $2) }
        XCTAssertFalse(branch(0, 3, 0).hasWork)
        XCTAssertTrue(branch(1, 0, 0).hasWork && branch(0, 0, 1).hasWork)
        XCTAssertEqual([branch(3, 0, 0).detail, branch(3, 1, 2).detail, branch(0, 0, 1).detail, branch(0, 0, 0).detail],
                       ["3 ahead", "3 ahead, 1 behind · 2 changed files", "1 changed file", "Up to date"])
        XCTAssertEqual([branch(3, 0, 0).dots, branch(30, 0, 0).dots], [3, 8])
    }

    // MARK: Helpers

    private func change(_ path: String, _ task: String, summary: String? = nil) -> TaskMerge.Change {
        TaskMerge.Change(path: path, task: task, summary: summary)
    }

    private func merge(_ changes: [TaskMerge.Change], fetches: Bool = false) async throws {
        try await TaskMerge(runner: runner).run(changes, into: main, identity: identity, fetches: fetches)
    }

    private func assertThrows(_ expected: TaskMergeError, line: UInt = #line, _ body: () async throws -> Void) async {
        do {
            try await body()
            XCTFail("No error", line: line)
        } catch { XCTAssertEqual(error as? TaskMergeError, expected, line: line) }
    }

    private func worktree(_ name: String) throws -> String {
        let path = root.appendingPathComponent(name).path
        try git(main.path, "worktree", "add", "-q", "-b", name, path)
        return path
    }

    private func read(_ name: String) -> String? { ProjectFile.read(main.path + "/" + name) }
    private func write(_ text: String, to path: String) throws { try text.write(toFile: path, atomically: true, encoding: .utf8) }
    private func commitAll(_ path: String, _ message: String) throws {
        try git(path, "add", ".")
        try git(path, "commit", "-q", "-m", message)
    }

    @discardableResult
    private func git(_ path: String, _ arguments: String...) throws -> String {
        let result = try runner.runNow("git", ["-C", path] + (identity.gitOptions + arguments))
        guard result.succeeded else { throw CommandError(command: "git", result: result) }
        return result.output.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

/// Runs git without the settings of the user.
private struct GitRunner: CommandRunner {
    func run(_ tool: String, _ arguments: [String]) async throws -> CommandResult { try runNow(tool, arguments) }

    func runNow(_ tool: String, _ arguments: [String]) throws -> CommandResult {
        let process = Process(), output = Pipe(), errors = Pipe()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        process.arguments = [tool] + arguments
        process.environment = ["PATH": HostSearchPath.value, "GIT_CONFIG_GLOBAL": "/dev/null", "GIT_CONFIG_SYSTEM": "/dev/null"]
        (process.standardOutput, process.standardError) = (output, errors)
        try process.run()
        let text = output.fileHandleForReading.readDataToEndOfFile(), errorText = errors.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return CommandResult(status: process.terminationStatus, output: String(decoding: text, as: UTF8.self),
                             errorOutput: String(decoding: errorText, as: UTF8.self))
    }
}
