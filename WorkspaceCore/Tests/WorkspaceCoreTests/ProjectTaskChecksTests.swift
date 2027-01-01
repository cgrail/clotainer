import XCTest
@testable import WorkspaceCore

/// Runs the real script of the `Stop` hook with test tools that only write what they got.
final class ProjectTaskChecksTests: XCTestCase {
    private var root: URL!
    private var worktree: String { root.appendingPathComponent("my worktree").path }
    private let lcov = "SF:a\\nLF:10\\nLH:9\\nend_of_record\\nSF:b\\nLF:30\\nLH:24\\nend_of_record\\n"

    override func setUpWithError() throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try write(#"{"status": "ready", "summary": "Done"}"#, to: ".clotainer/report.json")
    }

    override func tearDown() { try? FileManager.default.removeItem(at: root) }

    func testTheAppRunsTheTestsAndMeasuresTheCoverage() throws {
        try write(#"{"scripts": {"test": "jest --ci"}}"#, to: "package.json")
        try tool("npm", """
            cat "$CLAUDE_PROJECT_DIR/.clotainer/state"; echo "$@"
            for last; do :; done
            mkdir -p "${last#*=}"; printf '\(lcov)' > "${last#*=}/lcov.info"
            """)
        let progress = try runTests()
        XCTAssertEqual(progress.testsSucceeded, true)
        XCTAssertEqual(progress.coverage, 82.5)
        XCTAssertEqual(progress.state, .ready)
        let log = try XCTUnwrap(ProjectFile.read(worktree + "/.clotainer/checks.log"))
        XCTAssertTrue(log.contains("checking\nrun test -- --coverage --coverageReporters=lcov"), log)
    }

    func testFailedTestsInASubfolderStopTheTask() throws {
        try write("{}", to: "package.json")
        try write(#"{"scripts": {"test": "lint && jest"}}"#, to: "ui/package.json")
        try write("", to: "ui/pnpm-lock.yaml")
        try tool("pnpm", "echo \"$@\"; exit 3")
        let progress = try runTests()
        XCTAssertEqual(progress.testsSucceeded, false)
        XCTAssertNil(progress.coverage)
        XCTAssertEqual(progress.state, .question)
        XCTAssertTrue(ProjectFile.read(worktree + "/.clotainer/checks.log")?.hasSuffix("\nrun test\n") == true, "the options would go to the wrong command")
    }

    func testTheAppBuildsTheProjectAndRunsNoTestsAfterAFailure() throws {
        try write(#"{"scripts": {"build": "site build", "test": "mocha"}}"#, to: "package.json")
        try write("test:\n\ttrue\n", to: "Makefile")
        try tool("npm", "echo \"$@\"")
        var progress = try runTests()
        XCTAssertEqual([progress.buildSucceeded, progress.testsSucceeded], [true, true])
        try tool("npm", "echo \"$@\"; exit 2")
        progress = try runTests()
        XCTAssertEqual([progress.buildSucceeded, progress.testsSucceeded], [false, nil])
        XCTAssertEqual(progress.state, .question, "the report of Claude says ready")
        XCTAssertEqual(ProjectFile.read(worktree + "/.clotainer/checks.log"), "$ npm run build\nrun build\n")
    }

    func testTheSubfoldersGiveOnlyTheMissingResults() throws {
        try write(#"{"scripts": {"build": "site build"}}"#, to: "package.json")
        try write(#"{"scripts": {"build": "other", "test": "mocha"}}"#, to: "server/package.json")
        try tool("npm", "true")
        let progress = try runTests()
        XCTAssertEqual([progress.buildSucceeded, progress.testsSucceeded], [true, true])
        XCTAssertEqual(ProjectFile.read(worktree + "/.clotainer/checks.log"), "$ npm run build\n$ npm run test\n")
    }

    func testAProjectWithoutTestsHasNoResult() throws {
        try write(#"{"scripts": {"test": "echo \"Error: no test specified\" && exit 1"}}"#, to: "package.json")
        XCTAssertNil(try runTests().testsSucceeded)
        try write(#"{"scripts": {"test": "jest"}}"#, to: "package.json")
        try tool("npm", "exit 127")
        XCTAssertNil(try runTests().testsSucceeded, "the test tool is not installed")
        try FileManager.default.removeItem(atPath: worktree + "/package.json")
        try write("", to: "requirements.txt")
        try tool("python3", "[ \"$3\" = --version ] || [ \"$3\" = --help ] || exit 5")
        XCTAssertNil(try runTests().testsSucceeded, "pytest found no tests")
    }

    func testAQuestionRunsNoTestsAndDeletesTheOldResult() throws {
        try write("test:\n\ttrue\n", to: "Makefile")
        try tool("make", "true")
        XCTAssertEqual(try runTests().testsSucceeded, true)
        try write(#"{"status": "question", "summary": "Which color?"}"#, to: ".clotainer/report.json")
        XCTAssertNil(try runTests().testsSucceeded)
        XCTAssertNil(ProjectFile.read(worktree + "/.clotainer/checks.log"))
    }

    func testWithoutChecksTheHookOnlyWritesTheState() {
        XCTAssertFalse(ProjectTask(projectPath: "/ws/app", text: "Fix it", wantsBuild: false, wantsTests: false).settings.contains("checks.log"))
        XCTAssertTrue(ProjectTask(projectPath: "/ws/app", text: "Fix it").settings.contains("checks.log"))
    }

    // MARK: Helpers

    private func write(_ text: String, to name: String) throws {
        let file = URL(fileURLWithPath: worktree + "/" + name)
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try text.write(to: file, atomically: true, encoding: .utf8)
    }

    /// A test tool that runs `script`, in front of the real ones.
    private func tool(_ name: String, _ script: String) throws {
        let bin = root.appendingPathComponent("bin"), file = bin.appendingPathComponent(name)
        try FileManager.default.createDirectory(at: bin, withIntermediateDirectories: true)
        try "#!/bin/sh\n\(script)\n".write(to: file, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: file.path)
    }

    private func runTests() throws -> TaskProgress {
        let process = Process()
        // The `sh` of a Linux container is often dash.
        process.executableURL = URL(fileURLWithPath: "/bin/dash")
        process.arguments = ["-c", ProjectTask.checkScript(build: true, tests: true)]
        process.currentDirectoryURL = root
        process.environment = ["CLAUDE_PROJECT_DIR": worktree, "LANG": "de_DE.UTF-8",
                               "PATH": root.appendingPathComponent("bin").path + ":/usr/bin:/bin"]
        try process.run()
        process.waitUntilExit()
        XCTAssertEqual(process.terminationStatus, 0, "another exit code keeps Claude Code at work")
        return TaskProgress.read(worktree: worktree, isOpen: true)
    }
}
