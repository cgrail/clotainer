import Foundation

/// Merges the changes of one or more tasks into the branch of the main checkout.
/// Git first makes all merges without a change to a folder (`merge-tree`), then the main checkout moves forward one time.
/// So a conflict in one task leaves the main checkout as it was, also its files that are not committed.
public struct TaskMerge: Sendable {
    /// The worktree of a task, and the texts for its commits.
    public struct Change: Equatable, Sendable {
        public let path: String
        public let title: String
        let message: String

        /// `summary` is what Claude Code wrote about the task. It goes into the commit message.
        public init(path: String, task: String, summary: String?) {
            self.path = path
            let line = task.split(whereSeparator: \.isNewline).first.map(String.init) ?? "Task"
            title = line.count > 72 ? line.prefix(71) + "…" : line
            message = title + (summary.map { "\n\n" + $0 } ?? "")
        }
    }

    let runner: CommandRunner

    public init(runner: CommandRunner) { self.runner = runner }

    /// The title of the merge button, for example "Merge 2 Tasks into main and Push".
    public static func title(count: Int, branch: String, pushes: Bool) -> String {
        "Merge " + (count > 1 ? "\(count) Tasks " : "") + "into \(branch)" + (pushes ? " and Push" : "")
    }

    /// Commits the changes in the worktrees that are not committed, then merges all worktrees into `main`.
    /// - Parameter fetches: also gets the new commits of the remote into `main`, because a push needs them.
    public func run(_ changes: [Change], into main: EditorTarget, identity: GitIdentity?, fetches: Bool) async throws {
        guard main.branch != nil else { throw TaskMergeError.noBranch }
        let working = WorkingChanges(runner: runner), sync = GitSync(runner: runner)
        if fetches { try await sync.fetch(projectPath: main.projectPath) }
        var changed: [Change] = []
        for change in changes {
            // A commit of all files would also commit the marks of the conflicts.
            guard try await working.git(change.path, ["ls-files", "--unmerged"]).isEmpty else { throw TaskMergeError.unsolved(change.title) }
            if try await !working.files(in: change.path).isEmpty { changed.append(change) }
        }
        for change in changed { try await working.commit(message: change.message, identity: identity, in: change.path) }

        let head = try await commit("HEAD", in: main.path)
        var tip = head
        if fetches, let status = await sync.status(of: main), status.behind > 0 {
            tip = try await merge(commit("@{upstream}", in: main.path), named: "the new commits of the remote", into: tip, main.path, identity)
        }
        for change in changes {
            tip = try await merge(commit("HEAD", in: change.path), named: change.title, into: tip, main.path, identity)
        }
        guard tip != head else { return }
        // Git refuses when files that are not committed are in the way.
        _ = try await working.git(main.path, ["merge", "--ff-only", "--quiet", tip])
    }

    /// The commit with `tip` and `other`. It is one of them when it has the other one already.
    private func merge(_ other: String, named title: String, into tip: String, _ path: String, _ identity: GitIdentity?) async throws -> String {
        if try await isAncestor(other, of: tip, in: path) { return tip }
        if try await isAncestor(tip, of: other, in: path) { return other }
        let arguments = HostGit.arguments(in: path, ["merge-tree", "--write-tree", "--name-only", "--no-messages", "-z", tip, other])
        let result = try await runner.run("git", arguments)
        // The tree, then the files with a conflict.
        let fields = result.output.split(separator: "\0").map(String.init)
        if result.status == 1 { throw TaskMergeError.conflict(title, files: Array(fields.dropFirst())) }
        guard result.succeeded, let tree = fields.first else { throw CommandError(command: "git merge-tree", result: result) }
        let command = (identity?.gitOptions ?? []) + ["commit-tree", tree, "-p", tip, "-p", other, "-m", "Merge: " + title]
        return try await WorkingChanges(runner: runner).git(path, command).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func isAncestor(_ commit: String, of other: String, in path: String) async throws -> Bool {
        try await runner.run("git", HostGit.arguments(in: path, ["merge-base", "--is-ancestor", commit, other])).succeeded
    }

    private func commit(_ name: String, in path: String) async throws -> String {
        try await WorkingChanges(runner: runner).git(path, ["rev-parse", "--verify", name]).trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

public enum TaskMergeError: Error, Equatable, LocalizedError {
    case noBranch
    case unsolved(String)
    case conflict(String, files: [String])

    public var errorDescription: String? {
        switch self {
        case .noBranch: "The main checkout is on no branch. Switch it to a branch first."
        case .unsolved(let title): "“\(title)” has files with conflicts that nobody solved. Nothing was merged. Ask Claude Code with Follow Up to solve them."
        case .conflict(let title, let files):
            "“\(title)” conflicts with the main checkout or with another selected task in \(files.prefix(5).joined(separator: ", "))"
                + (files.count > 5 ? " and \(files.count - 5) more" : "")
                + ". Nothing was merged. Merge the other tasks first, then ask Claude Code with Follow Up to merge the main branch and solve the conflicts."
        }
    }
}

/// How the worktree of a task stands against the branch of the main checkout.
public struct TaskBranch: Equatable, Sendable {
    public let sync: BranchSync
    public let changedFiles: Int

    public init(sync: BranchSync, changedFiles: Int) {
        self.sync = sync
        self.changedFiles = changedFiles
    }

    /// `true` when the main checkout does not have all changes of the task.
    public var hasWork: Bool { sync.ahead > 0 || changedFiles > 0 }

    /// The points of the commits in the graph. A long branch shows only 8.
    public var dots: Int { min(sync.ahead, 8) }

    /// For example "3 ahead, 1 behind · 2 changed files".
    public var detail: String {
        [sync == BranchSync(ahead: 0, behind: 0) && changedFiles > 0 ? nil : sync.summary,
         changedFiles > 0 ? "\(changedFiles) changed \(changedFiles == 1 ? "file" : "files")" : nil].compactMap { $0 }.joined(separator: " · ")
    }
}
