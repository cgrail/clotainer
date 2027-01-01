import Foundation
import WorkspaceCore

/// **Tasks** of a project: each task gets a new worktree, and Claude Code works on it in the terminal of the worktree.
extension AppModel {
    /// Starts the draft of `project`. The page stays, so that the user can type the next task.
    func startDraft(of project: Project) {
        guard let draft = tasks.drafts[project.path], draft.canStart else { return }
        let task = ProjectTask(projectPath: project.path, text: draft.text.trimmingCharacters(in: .whitespacesAndNewlines),
                               photos: draft.photos, wantsScreenshots: draft.wantsScreenshots)
        tasks.drafts[project.path] = TaskDraft(wantsScreenshots: draft.wantsScreenshots)
        tasks.list.append(task)
        startTask(task)
    }

    /// Makes the worktree of `task` if it has none, starts its sandbox and then Claude Code.
    func startTask(_ task: ProjectTask) {
        guard tasks.starting.insert(task.id).inserted else { return }
        tasks.update(task.id) { $0.error = nil }
        let last = tasks.lastStart
        let worktree = Task {
            await last?.value
            return await Result { try await self.taskWorktree(task) }
        }
        tasks.lastStart = Task { _ = await worktree.value }
        Task {
            do {
                try await runClaude(on: task, in: worktree.value.get())
            } catch {
                tasks.update(task.id) { $0.error = error.localizedDescription }
            }
            // Before the end of the start, so that the old state does not show for a moment.
            await readTaskProgress()
            tasks.starting.remove(task.id)
        }
    }

    /// Converts the photos and adds them to the draft of the project in `projectPath`.
    func addPhotos(_ files: [URL], projectPath: String) async {
        tasks.drafts[projectPath, default: TaskDraft()].message = nil
        for file in files {
            do {
                let name = try await ProjectTask.addPhoto(file, runner: runner)
                tasks.drafts[projectPath, default: TaskDraft()].photos.append(name)
            } catch {
                tasks.drafts[projectPath, default: TaskDraft()].message = "\(file.lastPathComponent) is not an image that the app can read."
            }
        }
    }

    /// Shows the worktree of `task`: the terminal with Claude Code, or **Overview** if it is closed.
    func showTask(_ task: ProjectTask, view: WorkView? = nil) {
        guard let target = taskTarget(task) else { return }
        terminals.pickedViews[target.path] = view ?? (isOpen(task) ? .terminal : .overview)
        selectedPath = target.path
    }

    /// The worktree of `task`, or `nil` when it does not exist.
    func taskTarget(_ task: ProjectTask) -> EditorTarget? {
        task.worktreePath.flatMap { snapshot?.target(withPath: $0) }
    }

    /// Reads what Claude Code does with each task. A sandbox with an active task counts as used, so the idle stop does not stop it.
    func readTaskProgress() async {
        let open = Set(tasks.list.filter(isOpen).map(\.id))
        let list = tasks.list
        let progress = await Task.detached {
            list.reduce(into: [UUID: TaskProgress]()) { all, task in
                if let path = task.worktreePath { all[task.id] = TaskProgress.read(worktree: path, isOpen: open.contains(task.id)) }
            }
        }.value
        if tasks.progress != progress { tasks.progress = progress }
        for task in list where tasks.progress(of: task).isActive { idle.markUsed(task.worktreePath, at: .now) }
    }

    /// `true` while the terminal of Claude Code is open.
    private func isOpen(_ task: ProjectTask) -> Bool {
        guard let path = task.worktreePath, let pane = tasks.panes[task.id] else { return false }
        return terminals.tabs[path]?.allPanes.contains { $0.id == pane } ?? false
    }

    /// The worktree of `task` with its files. The branch starts at the last commit of the main checkout.
    private func taskWorktree(_ task: ProjectTask) async throws -> EditorTarget {
        var target = taskTarget(task)
        if task.worktreePath == nil, let root = snapshot?.rootPath, let project = snapshot?.projects.first(where: { $0.path == task.projectPath }) {
            let branch = ProjectTask.branch(for: task.text, taken: await branches(of: project)) { branch in
                let name = WorktreePlanner.folderName(project: project.name, branch: branch)
                return FileManager.default.fileExists(atPath: root + "/" + WorkspaceLayout.worktreesFolderName + "/" + name)
            }
            target = try await createWorktree(project: project, branch: branch, createBranch: true, baseRef: nil, selects: false)
            tasks.update(task.id) { $0.worktreePath = target?.path }
        }
        guard let target else { throw ProjectTaskError.noWorktree }
        try task.prepare(worktree: target.path)
        return target
    }

    private func runClaude(on task: ProjectTask, in target: EditorTarget) async throws {
        // A shell on the Mac needs no sandbox.
        if runtime(target) != .mac {
            openEditor(for: target)
            await starts[target.path]?.value
            guard case .running = sessions[target.path]?.state else { throw ProjectTaskError.sandboxStopped }
        }
        // The user can delete the task while the sandbox starts.
        guard tasks.list.contains(where: { $0.id == task.id }) else { return }
        tasks.panes[task.id] = terminals.start(ProjectTask.command, for: target)
    }
}

private extension Result where Failure == any Error {
    /// The result of `body`, like `Result(catching:)` for an async function.
    init(_ body: () async throws -> Success) async {
        do { self = .success(try await body()) } catch { self = .failure(error) }
    }
}
