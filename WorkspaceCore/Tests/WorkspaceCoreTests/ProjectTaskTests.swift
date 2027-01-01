import XCTest
@testable import WorkspaceCore

final class ProjectTaskTests: XCTestCase {
    private var root: URL!
    private var worktree: String { root.appendingPathComponent("worktree").path }
    private var photos: URL { root.appendingPathComponent("photos") }

    override func setUpWithError() throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(atPath: worktree, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: photos, withIntermediateDirectories: true)
    }

    override func tearDown() { try? FileManager.default.removeItem(at: root) }

    func testTheBranchComesFromTheTaskAndIsNew() {
        let branch = { (text: String, taken: [String]) in ProjectTask.branch(for: text, taken: taken) { $0 == "fix-it-2" } }
        XCTAssertEqual(branch("Add a login page!\nWith Google and with GitHub", []), "add-a-login-page-with-google")
        XCTAssertEqual(branch("Größe ändern", []), "grosse-andern")
        XCTAssertEqual(branch("🎉", ["task"]), "task-2")
        XCTAssertEqual(branch("Fix it", ["Fix-It"]), "fix-it-3")
        XCTAssertEqual(branch("Login", ["login/google"]), "login-2")
        XCTAssertEqual(branch(String(repeating: "a", count: 60), []), "task")
    }

    func testTheWorktreeGetsTheTaskAndGitDoesNotSeeIt() throws {
        try Data("jpeg".utf8).write(to: photos.appendingPathComponent("x.jpg"))
        let task = ProjectTask(projectPath: "/ws/app", text: "Use this color", photos: ["x.jpg"], wantsScreenshots: true)
        _ = try sh("git init -q")
        try task.prepare(worktree: worktree, photoFolder: photos)
        let text = try XCTUnwrap(ProjectFile.read(worktree + "/.clotainer/task.md"))
        XCTAssertTrue(text.contains("Use this color") && text.contains(".clotainer/photos/1.jpg") && text.contains(".clotainer/screenshots/"))
        XCTAssertEqual(ProjectFile.read(worktree + "/.clotainer/photos/1.jpg"), "jpeg")
        XCTAssertEqual(try sh("git status --porcelain"), "")
    }

    func testAStartAgainReplacesFilesOfAnOlderVersionOrOfASandbox() throws {
        let task = ProjectTask(projectPath: "/ws/app", text: "Fix it")
        try task.prepare(worktree: worktree, photoFolder: photos)
        try write("old", to: "task.md")
        try write("{}", to: "report.json")
        // A link must not lead the app to a file outside the worktree.
        let (settings, secret) = (worktree + "/.clotainer/settings.json", photos.path + "/secret")
        try "secret".write(toFile: secret, atomically: true, encoding: .utf8)
        try FileManager.default.removeItem(atPath: settings)
        try FileManager.default.createSymbolicLink(atPath: settings, withDestinationPath: secret)
        try task.prepare(worktree: worktree, photoFolder: photos)
        XCTAssertEqual(ProjectFile.read(settings), task.settings)
        XCTAssertEqual(ProjectFile.read(worktree + "/.clotainer/task.md"), task.prompt)
        XCTAssertEqual(ProjectFile.read(worktree + "/.clotainer/report.json"), "{}", "The results stay")
        XCTAssertEqual(ProjectFile.read(secret), "secret")

        try FileManager.default.removeItem(atPath: settings)
        try FileManager.default.createDirectory(atPath: settings, withIntermediateDirectories: true)
        XCTAssertThrowsError(try task.prepare(worktree: worktree, photoFolder: photos)) { XCTAssertEqual($0 as? ProjectTaskError, .otherFiles) }
    }

    func testTheAppDoesNotWriteThroughALinkOfTheProject() throws {
        try FileManager.default.createSymbolicLink(atPath: worktree + "/.clotainer", withDestinationPath: photos.path)
        XCTAssertThrowsError(try ProjectTask(projectPath: "/ws/app", text: "Fix it").prepare(worktree: worktree, photoFolder: photos))
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: photos.path), [])
    }

    func testAFailedPrepareLeavesNoFiles() {
        let task = ProjectTask(projectPath: "/ws/app", text: "Fix it", photos: ["gone.jpg"])
        XCTAssertThrowsError(try task.prepare(worktree: worktree, photoFolder: photos))
        XCTAssertFalse(FileManager.default.fileExists(atPath: worktree + "/.clotainer"))
    }

    func testTheHooksReportWhatClaudeDoes() throws {
        try ProjectTask(projectPath: "/ws/app", text: "Fix it").prepare(worktree: worktree, photoFolder: photos)
        XCTAssertEqual(read().state, .starting)
        for (event, state) in [("UserPromptSubmit", .working), ("PreToolUse", .question), ("PostToolUse", .working),
                               ("Notification", .question), ("Stop", .question)] as [(String, TaskProgress.State)] {
            try runHook(event)
            XCTAssertEqual(read().state, state, event)
            XCTAssertEqual(read().needsTerminal, event == "PreToolUse" || event == "Notification", event)
            XCTAssertTrue(read().isActive)
            XCTAssertEqual(read().isIdle, event == "Stop", event)
        }
        XCTAssertEqual(read(isOpen: false).state, .stopped)
        try runHook("PostToolUse")
        XCTAssertEqual(read(isOpen: false).state, .stopped, "the app was closed during the work")
    }

    func testTheReportSaysIfTheTaskIsReady() throws {
        try ProjectTask(projectPath: "/ws/app", text: "Fix it").prepare(worktree: worktree, photoFolder: photos)
        try runHook("Stop")
        try write(#"{"status":"ready","summary":"Done","build":"failed","tests":"failed","coverage":12}"#, to: "report.json")
        XCTAssertNil(read().testsSucceeded, "Claude does not report the tests")
        XCTAssertNil(read().buildSucceeded)
        try write("0\n", to: "build")
        XCTAssertNil(read().coverage)
        try write("0\n", to: "tests")
        try write("91.5\n", to: "coverage.txt")
        try FileManager.default.createDirectory(atPath: worktree + "/.clotainer/screenshots", withIntermediateDirectories: true)
        try write("png", to: "screenshots/a.png")
        try write("text", to: "screenshots/b.txt")
        try FileManager.default.createSymbolicLink(atPath: worktree + "/.clotainer/screenshots/c.png", withDestinationPath: "/etc/hosts")
        let ready = read(isOpen: false)
        XCTAssertEqual(ready.state, .ready)
        XCTAssertFalse(ready.isActive)
        XCTAssertEqual(ready.detail, "Done")
        XCTAssertEqual([ready.buildSucceeded, ready.testsSucceeded], [true, true])
        XCTAssertEqual(ready.coverage, 91.5)
        XCTAssertEqual(ready.screenshots, [worktree + "/.clotainer/screenshots/a.png"])

        try write("1\n", to: "tests")
        XCTAssertEqual(read().state, .question, "a task with failed tests is not ready")
        XCTAssertTrue(read().detail.contains("unit tests failed"))
        try write("1\n", to: "build")
        XCTAssertTrue(read().detail.contains("build failed"))
        for name in ["build", "tests"] { try FileManager.default.removeItem(atPath: worktree + "/.clotainer/" + name) }
        try write(#"{"status":"question","summary":"Which color?"}"#, to: "report.json")
        XCTAssertEqual(read().detail, "Which color?")
    }

    func testTheTaskKeepsItsConversation() throws {
        let task = ProjectTask(projectPath: "/ws/app", text: "Fix it"), id = task.id.uuidString.lowercased()
        let settings = ["--settings", ".clotainer/settings.json"], file = "follow-up-1.md"
        XCTAssertEqual(try shellWords(task.command(.first)), ["claude", "--session-id", id] + settings + ["Do the task in .clotainer/task.md"])
        XCTAssertEqual(try shellWords(task.command(.show)), ["claude", "--resume", id] + settings)
        for (turn, prompt) in [(.again, "Continue the task in .clotainer/task.md"),
                               (.followUp(file: file), "Do the follow-up in .clotainer/follow-up-1.md of the task in .clotainer/task.md")] as [(TaskTurn, String)] {
            let lines = task.command(turn).components(separatedBy: " || ")
            XCTAssertEqual(try lines.map(shellWords), [["claude", "--resume", id] + settings + [prompt], ["claude", "--session-id", id] + settings + [prompt]])
            XCTAssertLessThan(task.command(turn).utf8.count, 1000)
        }
        // A task that an older version saved.
        let old = try JSONDecoder().decode(ProjectTask.self, from: Data(
            #"{"id":"\#(id)","projectPath":"/ws/app","text":"Fix it","photos":[],"wantsScreenshots":false}"#.utf8))
        XCTAssertEqual(try shellWords(old.command(.show)), ["claude", "--continue"] + settings)
    }

    func testTheTaskAsksOnlyForTheSelectedResults() throws {
        let prompt = { (build: Bool, tests: Bool) in ProjectTask(projectPath: "/ws/app", text: "Fix it", wantsBuild: build, wantsTests: tests).prompt }
        XCTAssertTrue(prompt(true, false).contains("- Build the project. When"))
        XCTAssertTrue(prompt(false, true).contains("- Run the unit tests"))
        XCTAssertFalse(prompt(true, false).contains("run its unit tests"))
        XCTAssertFalse(prompt(false, false).contains("- Build") || prompt(false, false).contains("- Run the unit tests"))
        let old = try JSONDecoder().decode(ProjectTask.self, from: Data(
            #"{"id":"\#(UUID())","projectPath":"/ws/app","text":"Fix it","photos":[],"wantsScreenshots":false}"#.utf8))
        XCTAssertEqual(old.prompt, prompt(true, true))
    }

    func testTheAgentSelectsTheModelInEachStart() throws {
        let task = ProjectTask(projectPath: "/ws/app", text: "Fix it", agent: .opus)
        for turn in [.first, .again, .show] as [TaskTurn] {
            for line in task.command(turn).components(separatedBy: " || ") { XCTAssertTrue(line.contains("--model claude-opus-5-6 "), line) }
        }
        XCTAssertEqual(TaskAgent.allCases.map(\.title), ["Claude", "Claude Fable 5.2", "Claude Opus 5.6", "Claude Sonnet 5.6", "Claude Haiku 5.5"])
    }

    func testTheWorktreeGetsTheAttachments() async throws {
        let source = root.appendingPathComponent("my `log`\n1.txt"), link = root.appendingPathComponent("link.txt")
        try "error".write(to: source, atomically: true, encoding: .utf8)
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: source)
        let runner = FakeRunner()
        guard case .file(let name) = try await ProjectTask.attach(source, to: photos, runner: runner) else { return XCTFail("not a file") }
        XCTAssertEqual(runner.calls, [])
        XCTAssertEqual(ProjectTask.title(ofFile: name), "my--log--1.txt")
        for other in [link, photos] {
            do {
                _ = try await ProjectTask.attach(other, to: photos, runner: runner)
                XCTFail("\(other) is not a normal file")
            } catch { XCTAssertEqual(error as? ProjectTaskError, .notAFile(other.lastPathComponent)) }
        }
        let image = root.appendingPathComponent("a.png")
        try "png".write(to: image, atomically: true, encoding: .utf8)
        guard case .photo = try await ProjectTask.attach(image, to: photos, runner: runner) else { return XCTFail("not a photo") }

        let task = ProjectTask(projectPath: "/ws/app", text: "Fix it", files: [name, name])
        try task.prepare(worktree: worktree, photoFolder: photos)
        for path in [".clotainer/files/1-my--log--1.txt", ".clotainer/files/2-my--log--1.txt"] {
            XCTAssertEqual(ProjectFile.read(worktree + "/" + path), "error")
            XCTAssertTrue(task.prompt.contains("- `\(path)`"))
        }
        ProjectTask.deleteUnusedPhotos(tasks: [task], folder: photos)
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: photos.path), [name])
    }

    func testAFollowUpIsANewFileAndFollowsNoLink() throws {
        XCTAssertThrowsError(try ProjectTask.addFollowUp("Use blue", worktree: "/gone")) { XCTAssertEqual($0 as? ProjectTaskError, .noWorktree) }
        try ProjectTask(projectPath: "/ws/app", text: "Fix it").prepare(worktree: worktree, photoFolder: photos)
        let name = try ProjectTask.addFollowUp("Use 'blue'\nand red", worktree: worktree)
        XCTAssertEqual(ProjectFile.read(worktree + "/.clotainer/" + name), "Use 'blue'\nand red\n")
        XCTAssertNotEqual(try ProjectTask.addFollowUp("Again", worktree: worktree), name)

        try FileManager.default.removeItem(atPath: worktree + "/.clotainer")
        try FileManager.default.createSymbolicLink(atPath: worktree + "/.clotainer", withDestinationPath: photos.path)
        XCTAssertThrowsError(try ProjectTask.addFollowUp("Use blue", worktree: worktree))
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: photos.path), [])
    }

    func testAStartDoesNotShowTheStateOfTheStartBefore() throws {
        try ProjectTask(projectPath: "/ws/app", text: "Fix it").prepare(worktree: worktree, photoFolder: photos)
        try runHook("Stop")
        try write(#"{"status":"ready","summary":"Done"}"#, to: "report.json")
        let read = { (turn: TaskTurn, seconds: TimeInterval) in
            TaskProgress.read(worktree: self.worktree, isOpen: true, start: TaskStart(turn, date: .now + seconds))
        }
        XCTAssertEqual(read(.again, 60).state, .starting)
        XCTAssertFalse(read(.again, 60).isIdle)
        XCTAssertEqual(read(.again, -60).state, .ready)
        try runHook("PostToolUse")
        XCTAssertEqual(read(.again, -60).state, .working)
        XCTAssertEqual(read(.show, 60).state, .ready, "Claude only shows the conversation and does not work")
        XCTAssertTrue(read(.show, 60).isIdle)
    }

    func testEachStateHasAText() {
        XCTAssertEqual(TaskProgress.read(worktree: "/gone", isOpen: true).detail, "The worktree is gone.")
        let states: [TaskProgress.State] = [.starting, .working, .checking, .question, .ready, .stopped]
        XCTAssertEqual(Set(states.map { TaskProgress($0).detail }).count, states.count)
        let errors: [ProjectTaskError] = [.otherFiles, .noWorktree, .sandboxStopped, .notAFile("a")]
        XCTAssertEqual(Set(errors.map(\.localizedDescription)).count, errors.count)
    }

    func testTheTasksStayAfterARestartAndUnusedPhotosGo() async throws {
        let runner = FakeRunner()
        let name = try await ProjectTask.addPhoto(URL(fileURLWithPath: "/tmp/a.heic"), to: photos, runner: runner)
        XCTAssertEqual(runner.calls, [["sips", "-s", "format", "jpeg", "-Z", "2000", "/tmp/a.heic", "--out", photos.path + "/" + name]])
        for photo in [name, "old.jpg"] { try Data().write(to: photos.appendingPathComponent(photo)) }

        var task = ProjectTask(projectPath: "/ws/app", text: "Fix it", photos: [name], wantsScreenshots: true)
        task.worktreePath = worktree
        let url = root.appendingPathComponent("data/tasks.json")
        XCTAssertEqual(ProjectTask.load(from: url), [])
        try ProjectTask.save([task], to: url)
        XCTAssertEqual(ProjectTask.load(from: url), [task])
        ProjectTask.deleteUnusedPhotos(tasks: [task], folder: photos)
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: photos.path), [name])
    }

    func testTheErrorOfAnOldStartGoesAfterARestart() throws {
        var task = ProjectTask(projectPath: "/ws/app", text: "Fix it")
        task.error = "old"
        let url = root.appendingPathComponent("tasks.json")
        try ProjectTask.save([task], to: url)
        XCTAssertNil(try XCTUnwrap(ProjectTask.load(from: url).first).error)
    }

    // MARK: Helpers

    private func read(isOpen: Bool = true) -> TaskProgress { TaskProgress.read(worktree: worktree, isOpen: isOpen) }

    private func write(_ text: String, to name: String) throws {
        try text.write(toFile: worktree + "/.clotainer/" + name, atomically: true, encoding: .utf8)
    }

    /// Runs the command of a hook like Claude Code.
    private func runHook(_ event: String) throws {
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(ProjectTask(projectPath: "/ws/app", text: "Fix it").settings.utf8)) as? [String: [String: [[String: Any]]]])
        let hooks = try XCTUnwrap(json["hooks"]?[event]?.first?["hooks"] as? [[String: Any]])
        _ = try sh(XCTUnwrap(hooks.first?["command"] as? String))
    }

    private func sh(_ script: String) throws -> String {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/sh")
        process.arguments = ["-c", script]
        process.currentDirectoryURL = URL(fileURLWithPath: worktree)
        process.environment = ["CLAUDE_PROJECT_DIR": worktree, "PATH": HostSearchPath.value]
        let pipe = Pipe()
        process.standardOutput = pipe
        try process.run()
        process.waitUntilExit()
        return String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
    }
}
