import Foundation

/// What Claude Code does when the app starts it for a task.
public enum TaskTurn: Equatable, Sendable {
    /// The first start, in a new conversation.
    case first
    /// Continues the work in the old conversation.
    case again
    /// Only shows the old conversation.
    case show
    /// A follow-up of the user in the old conversation, with the name of its file from `ProjectTask.addFollowUp`.
    case followUp(file: String)
}

/// The last start of Claude Code for a task, to tell its state from the state of the start before.
public struct TaskStart: Equatable, Sendable {
    let date: Date
    /// `false` when Claude Code only shows the conversation, so no hook runs until the user types.
    let works: Bool

    public init(_ turn: TaskTurn, date: Date = .now) {
        self.date = date
        works = turn != .show
    }
}

extension ProjectTask {
    /// The line that starts Claude Code in the worktree. It is short, because a terminal takes at most 1024 bytes before
    /// its shell runs. So the texts of the user are in files.
    public func command(_ turn: TaskTurn) -> String {
        let prompt = Self.prompt(turn).map { [$0] } ?? []
        let claude = { (conversation: [String]) in
            TerminalCommand.line(["claude"] + conversation + (agent ?? .claude).arguments + ["--settings", Self.folderName + "/settings.json"] + prompt)
        }
        // A task of an older version has no ID for its conversation.
        guard let conversation = conversationID?.uuidString.lowercased() else { return claude(["--continue"]) }
        let (new, old) = (claude(["--session-id", conversation]), claude(["--resume", conversation]))
        return switch turn {
        case .first: new
        case .show: old
        // Without the old conversation, for example in another sandbox, a new one starts.
        // Claude Code refuses an ID that it knows, so a conversation that ends with an error does not start again.
        case .again, .followUp: old + " || " + new
        }
    }

    /// What the app tells Claude Code at the start. `chat` shows the text of the user in its place.
    static func prompt(_ turn: TaskTurn) -> String? {
        switch turn {
        case .first: "Do the task in \(folderName)/task.md"
        case .again: "Continue the task in \(folderName)/task.md"
        case .show: nil
        case .followUp(let file): "Do the follow-up in \(folderName)/\(file) of the task in \(folderName)/task.md"
        }
    }

    /// Writes a follow-up of the user into a new file in the worktree and returns its name.
    public static func addFollowUp(_ text: String, worktree: String) throws -> String {
        let name = "follow-up-" + UUID().uuidString.prefix(8).lowercased() + ".md"
        try replaceFile(name, with: text + "\n", worktree: worktree)
        return name
    }

    /// Writes `text` into a new file `name` in the folder of the task, in place of the old file.
    /// A sandbox can replace the folder or the file by a link, so the folder opens only on a path without links, and the file is always new.
    static func replaceFile(_ name: String, with text: String, worktree: String) throws {
        guard let root = realpath(worktree, nil) else { throw ProjectTaskError.noWorktree }
        defer { free(root) }
        let folder = open(String(cString: root) + "/" + folderName, O_RDONLY | O_DIRECTORY | O_NOFOLLOW_ANY)
        guard folder >= 0 else { throw ProjectTaskError.otherFiles }
        defer { close(folder) }
        unlinkat(folder, name, 0)
        let file = openat(folder, name, O_WRONLY | O_CREAT | O_EXCL, 0o644)
        guard file >= 0 else { throw ProjectTaskError.otherFiles }
        try FileHandle(fileDescriptor: file, closeOnDealloc: true).write(contentsOf: Data(text.utf8))
    }
}
