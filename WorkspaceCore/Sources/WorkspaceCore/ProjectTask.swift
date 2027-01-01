import Foundation

/// A task that the user typed in **Tasks** of a project. Claude Code works on it in its own worktree.
public struct ProjectTask: Codable, Equatable, Identifiable, Sendable {
    public let id: UUID
    public let projectPath: String
    public let text: String
    /// The names of the photos in `photoFolder`.
    public let photos: [String]
    public let wantsScreenshots: Bool
    /// `nil` until git made the worktree.
    public var worktreePath: String?
    /// Why the last start failed.
    public var error: String?

    public init(id: UUID = UUID(), projectPath: String, text: String, photos: [String] = [], wantsScreenshots: Bool = false) {
        self.id = id
        self.projectPath = projectPath
        self.text = text
        self.photos = photos
        self.wantsScreenshots = wantsScreenshots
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

    /// Starts Claude Code in the worktree. The line is short, because a terminal takes at most 1024 bytes before its shell runs.
    public static let command = TerminalCommand.line(["claude", "--settings", folderName + "/settings.json",
                                                      "Do the task in \(folderName)/task.md"])

    /// Hooks of Claude Code that write into the file `state` what Claude does now. The option `--settings` adds them to the hooks of the user.
    static let settings: String = {
        let hook = { (state: String, matcher: String) -> [[String: Any]] in
            [["matcher": matcher, "hooks": [["type": "command", "command": "echo \(state) > \"$CLAUDE_PROJECT_DIR/\(folderName)/state\""]]]]
        }
        let json: [String: Any] = ["hooks": [
            "UserPromptSubmit": hook("working", ""),
            "PreToolUse": hook("question", "AskUserQuestion|ExitPlanMode"),
            "PostToolUse": hook("working", ""),
            // Without the notification that comes when Claude is done and the user does not type.
            "Notification": hook("question", "permission_prompt|elicitation_dialog"),
            "Stop": hook("stopped", ""),
            "SessionEnd": hook("stopped", "")]]
        let data = try! JSONSerialization.data(withJSONObject: json, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])
        return String(decoding: data, as: UTF8.self) + "\n"
    }()

    /// The text of `task.md`.
    var prompt: String {
        let folder = Self.folderName
        var lines = ["# Task", "", text, ""]
        if !photos.isEmpty {
            lines += ["Look at the photos of the task first:", ""]
            lines += photos.indices.map { "- `\(folder)/photos/\($0 + 1).jpg`" } + [""]
        }
        lines += ["## Rules", "",
                  "- This git worktree has its own branch for the task. If it already has changes for the task, continue from them.",
                  "- Follow the instructions of the project, like `CLAUDE.md`.",
                  "- Build the project and run its unit tests, if it has them. Measure the test coverage if the project has a tool for it.",
                  "- Do not push. Commit only if the instructions of the project ask for it."]
        if wantsScreenshots {
            lines.append("- Make screenshots of the result as PNG files in `\(folder)/screenshots/`. If this is not possible, say why in the summary.")
        }
        lines += ["- At the end of each turn, write `\(folder)/report.json`, also when you have a question. The app shows it to the user:", "",
                  "```json",
                  #"{"status": "ready", "summary": "What you did, in one sentence", "build": "ok", "tests": "ok", "coverage": 91.5}"#,
                  "```", "",
                  "`status` is `ready` only when the task is done. Else it is `question`, and `summary` is your question. "
                      + "`build` and `tests` are `ok` or `failed`. `coverage` is the line coverage in percent. "
                      + "Leave out what the project does not have or what you did not run.", ""]
        return lines.joined(separator: "\n")
    }

    /// Writes the files of the task into the new worktree. If they are there, it checks them:
    /// a sandbox can write them, and the worktree can run on the Mac now, where changed hooks must not run.
    public func prepare(worktree: String, photoFolder: URL = photoFolder) throws {
        let folder = URL(fileURLWithPath: worktree).appendingPathComponent(Self.folderName)
        let files = ["settings.json": Self.settings, "task.md": prompt]
        let fileManager = FileManager.default
        // Also true for a link, which a commit of the project can have.
        if (try? fileManager.attributesOfItem(atPath: folder.path)) != nil {
            guard files.allSatisfy({ ProjectFile.read(folder.path + "/" + $0.key) == $0.value }) else { throw ProjectTaskError.otherFiles }
            return
        }
        do {
            try fileManager.createDirectory(at: folder.appendingPathComponent("photos"), withIntermediateDirectories: true)
            try "*\n".write(to: folder.appendingPathComponent(".gitignore"), atomically: true, encoding: .utf8)
            for (index, photo) in photos.enumerated() {
                try fileManager.copyItem(at: photoFolder.appendingPathComponent(photo), to: folder.appendingPathComponent("photos/\(index + 1).jpg"))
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

    /// The photos of all tasks, until the worktree of the task has a copy.
    public static var photoFolder: URL { AppFolders.applicationSupport.appendingPathComponent("task-photos") }

    /// Returns no tasks when the file is missing or cannot be read.
    public static func load(from url: URL = standardURL) -> [ProjectTask] {
        (try? Data(contentsOf: url)).flatMap { try? JSONDecoder().decode([ProjectTask].self, from: $0) } ?? []
    }

    public static func save(_ tasks: [ProjectTask], to url: URL = standardURL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(tasks).write(to: url, options: .atomic)
    }

    /// Saves the image `file` as a JPEG of at most 2000 pixels in `folder` and returns its name. Claude cannot read each format, like HEIC.
    public static func addPhoto(_ file: URL, to folder: URL = photoFolder, runner: CommandRunner) async throws -> String {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let name = UUID().uuidString + ".jpg"
        try await runner.runChecked("sips", ["-s", "format", "jpeg", "-Z", "2000", file.path, "--out", folder.appendingPathComponent(name).path])
        return name
    }

    /// Deletes the photos that no task of `tasks` has, for example of a deleted task.
    public static func deleteUnusedPhotos(tasks: [ProjectTask], folder: URL = photoFolder) {
        let used = Set(tasks.flatMap(\.photos))
        for name in (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? [] where !used.contains(name) {
            try? FileManager.default.removeItem(at: folder.appendingPathComponent(name))
        }
    }
}

public enum ProjectTaskError: Error, Equatable, LocalizedError {
    case otherFiles
    case noWorktree
    case sandboxStopped

    public var errorDescription: String? {
        switch self {
        case .otherFiles: "The folder \(ProjectTask.folderName) in the worktree has other files than the app wrote. Delete the folder and start the task again."
        case .noWorktree: "The app does not find the worktree of the task."
        case .sandboxStopped: "The sandbox of the worktree does not run. Click the task to see why."
        }
    }
}
