import Foundation
import WorkspaceCore

/// **Tasks** of a project: each task gets a new worktree, and Claude Code works on it in the terminal of the worktree.
extension AppModel {
    /// Starts the draft of `project`. The page stays, so that the user can type the next task.
    func startDraft(of project: Project) {
        guard let draft = tasks.drafts[project.path], draft.canStart else { return }
        let task = ProjectTask(projectPath: project.path, text: draft.text.trimmingCharacters(in: .whitespacesAndNewlines),
                               photos: draft.photos, files: draft.files, wantsBuild: draft.wantsBuild, wantsTests: draft.wantsTests,
                               wantsScreenshots: draft.wantsScreenshots, agent: draft.agent)
        tasks.drafts[project.path] = draft.next
        tasks.list.append(task)
        startTask(task, .first)
    }

    /// Gives the follow-up that the user typed to Claude Code, in the old conversation.
    func sendFollowUp(of task: ProjectTask) {
        let text = (tasks.followUps[task.id] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, canSendFollowUp(of: task), let path = task.worktreePath else { return }
        do {
            let file = try ProjectTask.addFollowUp(text, worktree: path)
            startTask(task, .followUp(file: file))
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// A start ends the Claude Code that runs, so it must not work. After a failed start, the user can send the follow-up again.
    func canSendFollowUp(of task: ProjectTask) -> Bool {
        tasks.progress(of: task).isIdle || task.error != nil
    }

    /// Shows **Chat** of the task, or the terminal when Claude Code waits for an answer there.
    func open(_ task: ProjectTask) {
        if tasks.progress(of: task).needsTerminal || task.conversationID == nil {
            showConversation(of: task)
        } else {
            tasks.chatID = task.id
        }
    }

    /// Shows the conversation with Claude Code in the terminal of the worktree. If the terminal is closed, the old conversation opens again.
    func showConversation(of task: ProjectTask) {
        if !isOpen(task), taskTarget(task) != nil { startTask(task, .show) }
        showTask(task, view: .terminal)
    }

    /// Makes the worktree of `task` if it has none, starts its sandbox and then Claude Code for `turn`.
    func startTask(_ task: ProjectTask, _ turn: TaskTurn) {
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
                try await runClaude(on: task, in: worktree.value.get(), turn)
            } catch {
                tasks.update(task.id) { $0.error = error.localizedDescription }
            }
            // Before the end of the start, so that the old state does not show for a moment.
            await readTaskProgress()
            tasks.starting.remove(task.id)
        }
    }

    /// Adds the files to the draft of the project in `projectPath`.
    func addAttachments(_ files: [URL], projectPath: String) async {
        tasks.drafts[projectPath, default: TaskDraft()].message = nil
        for file in files {
            do {
                switch try await ProjectTask.attach(file, runner: runner) {
                case .photo(let name): tasks.drafts[projectPath, default: TaskDraft()].photos.append(name)
                case .file(let name): tasks.drafts[projectPath, default: TaskDraft()].files.append(name)
                }
            } catch {
                tasks.drafts[projectPath, default: TaskDraft()].message = error.localizedDescription
            }
        }
    }

    /// Shows `view` of the worktree of `task`.
    func showTask(_ task: ProjectTask, view: WorkView) {
        guard let target = taskTarget(task) else { return }
        terminals.pickedViews[target.path] = view
        selectedPath = target.path
    }

    /// The worktree of `task`, or `nil` when it does not exist.
    func taskTarget(_ task: ProjectTask) -> EditorTarget? {
        task.worktreePath.flatMap { snapshot?.target(withPath: $0) }
    }

    /// Reads what Claude Code does with each task. A sandbox with an active task counts as used, so the idle stop does not stop it.
    func readTaskProgress() async {
        let open = Set(tasks.list.filter(isOpen).map(\.id))
        let (list, starts) = (tasks.list, tasks.starts)
        let progress = await Task.detached {
            list.reduce(into: [UUID: TaskProgress]()) { all, task in
                if let path = task.worktreePath { all[task.id] = TaskProgress.read(worktree: path, isOpen: open.contains(task.id), start: starts[task.id]) }
            }
        }.value
        if tasks.progress != progress { tasks.progress = progress }
        await readTaskBranches()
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

    private func runClaude(on task: ProjectTask, in target: EditorTarget, _ turn: TaskTurn) async throws {
        // A shell on the Mac needs no sandbox.
        if runtime(target) != .mac {
            openEditor(for: target)
            await starts[target.path]?.value
            guard case .running = sessions[target.path]?.state else { throw ProjectTaskError.sandboxStopped }
        }
        // The user can delete the task while the sandbox starts.
        guard tasks.list.contains(where: { $0.id == task.id }) else { return }
        if let pane = tasks.panes[task.id], isOpen(task) {
            terminals.close(paneID: pane, path: target.path)
            // The old Claude Code writes its last state when it ends. It must be older than the new start.
            try await Task.sleep(for: .seconds(1))
        }
        tasks.starts[task.id] = TaskStart(turn)
        tasks.panes[task.id] = terminals.start(task.command(turn), for: target)
        if case .followUp = turn { tasks.followUps[task.id] = nil }
    }
}

private extension Result where Failure == any Error {
    /// The result of `body`, like `Result(catching:)` for an async function.
    init(_ body: () async throws -> Success) async {
        do { self = .success(try await body()) } catch { self = .failure(error) }
    }
}
