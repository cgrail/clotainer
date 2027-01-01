import Foundation

/// What **Tasks** shows about a task. It comes from the files that the hooks and Claude Code write into the worktree
/// (`ProjectTask.settings` and `ProjectTask.prompt`), so each text in it can be wrong: show it only as plain text.
public struct TaskProgress: Equatable, Sendable {
    public enum State: Equatable, Sendable {
        case starting, working, checking, question, ready, stopped
        case failed(String)
    }

    public var state: State
    public var summary: String?
    /// The results of `ProjectTask.checkScript`. `nil` when the project has no build or no tests that the app can run.
    public var buildSucceeded: Bool?
    public var testsSucceeded: Bool?
    /// The line coverage in percent, from the same script.
    public var coverage: Double?
    /// The paths of the screenshots, at most 6.
    public var screenshots: [String] = []
    /// `true` when Claude ended its turn or its terminal is closed. Then the user can write a follow-up or merge the changes.
    public var isIdle = false

    public init(_ state: State) { self.state = state }

    /// `true` while the sandbox must run: Claude works, or keeps the conversation for an answer.
    public var isActive: Bool { [.starting, .working, .checking, .question].contains(state) }

    /// `true` when Claude Code can have a question that the user can only answer in the terminal, like for a permission.
    /// **Chat** does not show it.
    public var needsTerminal: Bool { state == .starting || (state == .question && !isIdle) }

    /// The line under the task.
    public var detail: String {
        switch state {
        case .starting: "Starting… If Claude Code asks you to sign in or to trust the folder, click the task to answer."
        case .working: "Claude Code works on it."
        case .checking: "The app checks the build and the unit tests."
        case .question where buildSucceeded == false || testsSucceeded == false:
            "The \(buildSucceeded == false ? "build" : "unit tests") failed. Use Follow Up to ask Claude Code to fix this. The output is in \(ProjectTask.folderName)/checks.log."
        case .question: summary ?? "Claude Code waits for you. Click the task to answer."
        case .ready: summary ?? "Ready"
        case .stopped: "Claude Code does not run. Right-click the task to start it again."
        case .failed(let message): message
        }
    }

    /// Reads the files in `worktree`. `isOpen`: the terminal of Claude Code is open. `start`: its last start since the app runs.
    public static func read(worktree: String, isOpen: Bool, start: TaskStart? = nil) -> TaskProgress {
        guard FileManager.default.fileExists(atPath: worktree) else { return TaskProgress(.failed("The worktree is gone.")) }
        let folder = worktree + "/" + ProjectTask.folderName
        var state = ProjectFile.read(folder + "/state")?.trimmingCharacters(in: .whitespacesAndNewlines)
        // The state of the start before says nothing about this one.
        let date = (try? FileManager.default.attributesOfItem(atPath: folder + "/state"))?[.modificationDate] as? Date
        if isOpen, let start, let date, date < start.date { state = start.works ? nil : "stopped" }
        var stopped = TaskProgress(.stopped)
        stopped.isIdle = true
        // Without a terminal, for example after a restart of the app, no hook reports the end of Claude.
        guard state == "stopped" else {
            guard isOpen else { return stopped }
            return TaskProgress(["working": .working, "checking": .checking, "question": .question][state] ?? .starting)
        }
        guard let report = ProjectFile.object(ProjectFile.read(folder + "/report.json")) else {
            if isOpen { stopped.state = .question }
            return stopped
        }
        var progress = TaskProgress(.question)
        progress.isIdle = true
        progress.summary = (report["summary"] as? String).flatMap { $0.isEmpty ? nil : String($0.prefix(500)) }
        let result = { (name: String) in ProjectFile.read(folder + "/" + name)?.trimmingCharacters(in: .whitespacesAndNewlines) }
        progress.buildSucceeded = result("build").map { $0 == "0" }
        progress.testsSucceeded = result("tests").map { $0 == "0" }
        progress.coverage = result("coverage.txt").flatMap(Double.init).map { min(max($0, 0), 100) }
        // A task with a failed build or failed tests is not ready, whatever the report says.
        if report["status"] as? String == "ready", progress.buildSucceeded != false, progress.testsSucceeded != false { progress.state = .ready }
        progress.screenshots = screenshots(in: folder + "/screenshots")
        return progress
    }

    /// Only normal files: a link could point to another file, and a read of a pipe would not end.
    private static func screenshots(in folder: String) -> [String] {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder)) ?? []
        return Array(names.filter { ["png", "jpg", "jpeg"].contains(($0 as NSString).pathExtension.lowercased()) }.sorted()
            .map { folder + "/" + $0 }.filter { ProjectFile.readStart($0) != nil }.prefix(6))
    }
}
