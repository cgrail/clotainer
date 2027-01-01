import Foundation

/// A task that the user typed in **Tasks** of a project. Claude Code works on it in its own worktree.
public struct ProjectTask: Codable, Equatable, Identifiable, Sendable {
    public let id: UUID
    public let projectPath: String
    public let text: String
    /// The names of the photos in `photoFolder`.
    public let photos: [String]
    /// The names of the other files in `photoFolder`. This and the next values are `nil` in a task of an older version.
    public let files: [String]?
    public let wantsBuild: Bool?
    public let wantsTests: Bool?
    public let wantsScreenshots: Bool
    public let agent: TaskAgent?
    /// The ID of the conversation with Claude Code. `nil` in a task of an older version.
    public let conversationID: UUID?
    /// `nil` until git made the worktree.
    public var worktreePath: String?
    /// `true` after a merge into the main checkout. A follow-up can add new changes after it. See `TaskBranch.hasWork`.
    public var wasMerged: Bool?
    /// Why the last start failed.
    public var error: String?

    public init(id: UUID = UUID(), projectPath: String, text: String, photos: [String] = [], files: [String] = [],
                wantsBuild: Bool = true, wantsTests: Bool = true, wantsScreenshots: Bool = false, agent: TaskAgent = .claude) {
        self.id = id
        self.projectPath = projectPath
        self.text = text
        self.photos = photos
        self.files = files
        self.wantsBuild = wantsBuild
        self.wantsTests = wantsTests
        self.wantsScreenshots = wantsScreenshots
        self.agent = agent
        conversationID = id
    }

    // MARK: Branch

    /// A branch name from the first words of `text`, like `add-a-login-page`. A number at the end makes it new.
    /// - Parameters:
    ///   - taken: the local and remote branches. Git also refuses `login` when `login/google` exists.
    ///   - folderExists: tells if the worktree folder of a branch already exists.
    public static func branch(for text: String, taken: [String], folderExists: (String) -> Bool) -> String {
        let latin = text.applyingTransform(.toLatin, reverse: false) ?? text
        let words = latin.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en_US_POSIX"))
            .split { !($0.isASCII && ($0.isLetter || $0.isNumber)) }
        var name = ""
        for word in words.prefix(6) where name.count + word.count < 40 { name += (name.isEmpty ? "" : "-") + word }
        if name.isEmpty { name = "task" }
        // The file system of the Mac does not see the case of a name.
        let taken = taken.map { $0.lowercased() }
        func isFree(_ branch: String) -> Bool {
            !taken.contains { $0 == branch || $0.hasPrefix(branch + "/") } && !folderExists(branch)
        }
        var (branch, number) = (name, 2)
        while !isFree(branch) { (branch, number) = ("\(name)-\(number)", number + 1) }
        return branch
    }

    // MARK: Files in the worktree

    /// The folder in the worktree with the files of the task. It has a `.gitignore` for itself, so git does not see it.
    static let folderName = ".clotainer"

    /// Hooks of Claude Code that write into the file `state` what Claude does now. The option `--settings` adds them to the hooks of the user.
    var settings: String {
        let hook = { (state: String, matcher: String) -> [[String: Any]] in
            [["matcher": matcher, "hooks": [["type": "command", "command": "echo \(state) > \"$CLAUDE_PROJECT_DIR/\(Self.folderName)/state\""]]]]
        }
        // One hook for the checks and the state, because Claude Code runs the hooks of an event at the same time.
        let (build, tests) = (wantsBuild ?? true, wantsTests ?? true)
        let checks: [[String: Any]] = [["matcher": "", "hooks": [["type": "command", "command": Self.checkScript(build: build, tests: tests),
                                                                  "timeout": 3600, "statusMessage": "clotainer checks the result"]]]]
        let json: [String: Any] = ["hooks": [
            "UserPromptSubmit": hook("working", ""),
            "PreToolUse": hook("question", "AskUserQuestion|ExitPlanMode"),
            "PostToolUse": hook("working", ""),
            // Without the notification that comes when Claude is done and the user does not type.
            "Notification": hook("question", "permission_prompt|elicitation_dialog"),
            "Stop": build || tests ? checks : hook("stopped", ""),
            "SessionEnd": hook("stopped", "")]]
        let data = try! JSONSerialization.data(withJSONObject: json, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])
        return String(decoding: data, as: UTF8.self) + "\n"
    }

    /// The text of `task.md`.
    var prompt: String {
        let folder = Self.folderName
        var lines = ["# Task", "", text, ""]
        if !photos.isEmpty {
            lines += ["Look at the photos of the task first:", ""]
            lines += photos.indices.map { "- `\(folder)/photos/\($0 + 1).jpg`" } + [""]
        }
        if let files, !files.isEmpty {
            lines += ["Read the files of the task first:", ""]
            lines += files.enumerated().map { "- `\(folder)/\(Self.path(ofFile: $1, at: $0))`" } + [""]
        }
        lines += ["## Rules", "",
                  "- This git worktree has its own branch for the task. If it already has changes for the task, continue from them.",
                  "- Follow the instructions of the project, like `CLAUDE.md`.",
                  checks,
                  "- Do not push. Commit only if the instructions of the project ask for it."].compactMap { $0 }
        if wantsScreenshots {
            lines.append("- Make screenshots of the result as PNG files in `\(folder)/screenshots/`. If this is not possible, say why in the summary.")
        }
        lines += ["- At the end of each turn, write `\(folder)/report.json`, also when you have a question. The app shows it to the user:", "",
                  "```json",
                  #"{"status": "ready", "summary": "What you did, in one sentence"}"#,
                  "```", "",
                  "`status` is `ready` only when the task is done. Else it is `question`, and `summary` is your question. "
                      + "Do not write results of the build, the unit tests or the test coverage: the app checks them.", ""]
        return lines.joined(separator: "\n")
    }

    /// The line of `task.md` for the build and the tests. The app runs them again, see `checkScript`.
    private var checks: String? {
        let work: String? = switch (wantsBuild ?? true, wantsTests ?? true) {
        case (true, true): "- Build the project and run its unit tests, if it has them."
        case (true, false): "- Build the project."
        case (false, true): "- Run the unit tests of the project, if it has them."
        case (false, false): nil
        }
        return work.map {
            $0 + " When you report `ready`, the app does this again, so install the packages that it needs. The output is in `\(Self.folderName)/checks.log`."
        }
    }

    /// Writes the files of the task into the new worktree. If they are there, it replaces the ones with another text:
    /// an older version of the app wrote them, or a sandbox changed them. The worktree can run on the Mac now, where changed hooks must not run.
    public func prepare(worktree: String, photoFolder: URL = photoFolder) throws {
        let folder = URL(fileURLWithPath: worktree).appendingPathComponent(Self.folderName)
        let files = ["settings.json": settings, "task.md": prompt]
        let fileManager = FileManager.default
        // Also true for a link, which a commit of the project can have.
        if (try? fileManager.attributesOfItem(atPath: folder.path)) != nil {
            for (name, text) in files where ProjectFile.read(folder.path + "/" + name) != text {
                try Self.replaceFile(name, with: text, worktree: worktree)
            }
            return
        }
        do {
            try fileManager.createDirectory(at: folder.appendingPathComponent("photos"), withIntermediateDirectories: true)
            try "*\n".write(to: folder.appendingPathComponent(".gitignore"), atomically: true, encoding: .utf8)
            for (index, photo) in photos.enumerated() {
                try fileManager.copyItem(at: photoFolder.appendingPathComponent(photo), to: folder.appendingPathComponent("photos/\(index + 1).jpg"))
            }
            if let files = self.files, !files.isEmpty {
                try fileManager.createDirectory(at: folder.appendingPathComponent("files"), withIntermediateDirectories: true)
                for (index, file) in files.enumerated() {
                    try fileManager.copyItem(at: photoFolder.appendingPathComponent(file),
                                             to: folder.appendingPathComponent(Self.path(ofFile: file, at: index)))
                }
            }
            for (name, text) in files { try text.write(to: folder.appendingPathComponent(name), atomically: true, encoding: .utf8) }
        } catch {
            try? fileManager.removeItem(at: folder)
            throw error
        }
    }

    // MARK: Saved data

    /// `~/Library/Application Support/clotainer/tasks.json`.
    public static var standardURL: URL { AppFolders.applicationSupport.appendingPathComponent("tasks.json") }

    /// The photos and files of all tasks, until the worktree of the task has a copy.
    public static var photoFolder: URL { AppFolders.applicationSupport.appendingPathComponent("task-photos") }

    /// Returns no tasks when the file is missing or cannot be read. The error of a start before the last quit is old,
    /// so the task shows its last result again.
    public static func load(from url: URL = standardURL) -> [ProjectTask] {
        var tasks = (try? Data(contentsOf: url)).flatMap { try? JSONDecoder().decode([ProjectTask].self, from: $0) } ?? []
        for index in tasks.indices { tasks[index].error = nil }
        return tasks
    }

    public static func save(_ tasks: [ProjectTask], to url: URL = standardURL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(tasks).write(to: url, options: .atomic)
    }
}

public enum ProjectTaskError: Error, Equatable, LocalizedError {
    case otherFiles
    case noWorktree
    case sandboxStopped
    case notAFile(String)

    public var errorDescription: String? {
        switch self {
        case .otherFiles: "The app cannot write into the folder \(ProjectTask.folderName) of the worktree. Delete the folder and start the task again."
        case .noWorktree: "The app does not find the worktree of the task."
        case .notAFile(let name): "\(name) is a folder, a link or a file that the app cannot read. Add a normal file."
        case .sandboxStopped: "The sandbox of the worktree does not run. Right-click the task and select Show Terminal to see why."
        }
    }
}
