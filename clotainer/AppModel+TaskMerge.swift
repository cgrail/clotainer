import Foundation
import WorkspaceCore

/// Brings the changes of the tasks into the main checkout of their project.
extension AppModel {
    /// Merges `list` together into `main`. With `pushes`, the app pushes one time after all merges.
    func merge(_ list: [ProjectTask], into main: EditorTarget, pushes: Bool) async {
        let changes = list.filter(tasks.canMerge).compactMap { task in
            task.worktreePath.map { TaskMerge.Change(path: $0, task: task.text, summary: tasks.progress(of: task).summary) }
        }
        guard !changes.isEmpty, tasks.merging.insert(main.projectPath).inserted else { return }
        defer { tasks.merging.remove(main.projectPath) }
        var isMerged = false
        do {
            try await TaskMerge(runner: runner).run(changes, into: main, identity: await gitIdentity(), fetches: pushes)
            isMerged = true
        } catch {
            errorMessage = error.localizedDescription
        }
        // Also after an error: the changes of the worktrees can be committed now.
        for path in changes.map(\.path) + [main.path] {
            await noteChanges(try? await WorkingChanges(runner: runner).files(in: path), in: path)
        }
        await refreshSync(of: main)
        if isMerged {
            for task in list where changes.contains(where: { $0.path == task.worktreePath }) {
                tasks.update(task.id) { $0.wasMerged = true }
                tasks.selected.remove(task.id)
            }
        }
        await readTaskBranches()
        if isMerged, pushes { await push(main) }
    }

    /// Counts the commits of each task against the branch of the main checkout.
    func readTaskBranches() async {
        let sync = gitSync
        let pairs = tasks.list.compactMap { task -> (UUID, EditorTarget, String)? in
            guard let target = taskTarget(task),
                  let main = snapshot?.projects.first(where: { $0.path == task.projectPath })?.mainCheckout.branch else { return nil }
            return (task.id, target, "refs/heads/" + main)
        }
        let counts = await withTaskGroup(of: (UUID, String, BranchSync?).self) { group in
            for (id, target, main) in pairs { group.addTask { (id, target.path, await sync.status(of: target, against: main)) } }
            return await group.reduce(into: [UUID: TaskBranch]()) { all, item in
                all[item.0] = item.2.map { TaskBranch(sync: $0, changedFiles: changedFileCounts[item.1] ?? 0) }
            }
        }
        if tasks.branches != counts { tasks.branches = counts }
        // Hidden selections must not be part of a merge, for example of a task that works again.
        let selected = tasks.selected.intersection(tasks.list.filter(tasks.canMerge).map(\.id))
        if tasks.selected != selected { tasks.selected = selected }
    }
}
