import Foundation
import WorkspaceCore

/// Fetches the projects and moves branches forward to their upstream branches.
extension AppModel {
    /// How many pull requests **New Worktree** shows first, and how many **Load More** adds.
    static let pullRequestPage = 50

    /// Fetches each project, then counts the commits of each branch against its upstream branch.
    /// With `updatesBranches`, or the setting, it moves each branch forward that has no own commits.
    func fetchAll(updatesBranches: Bool = false) async {
        guard let snapshot, !isFetching else { return }
        isFetching = true
        defer { isFetching = false }
        for project in snapshot.projects {
            // Offline or without access the fetch fails. The counts then come from the last fetch.
            try? await gitSync.fetch(projectPath: project.path)
            await loadPullRequests(of: project.path)
            for target in [project.mainCheckout] + project.worktrees {
                var sync = await gitSync.status(of: target)
                let changedFiles = settings.updatesAutomatically(target.path)
                    ? (try? await WorkingChanges(runner: runner).files(in: target.path))?.count : nil
                // Git refuses when changes are in the way. The next fetch tries again, with no message.
                if updatesBranches || settings.updatesAfterFetch(target.path, changedFiles: changedFiles),
                   sync?.canFastForward == true,
                   (try? await gitSync.update(target)) != nil {
                    sync = await gitSync.status(of: target)
                }
                branchSyncs[target.path] = sync
            }
        }
        fetchCount += 1
    }

    /// Reads the newest open pull requests of the project, and `more` than it has now. Without GitHub, the list stays.
    func loadPullRequests(of projectPath: String, more: Int = 0) async {
        let known = openPullRequests[projectPath] ?? []
        let limit = max(Self.pullRequestPage, known.count + more)
        openPullRequests[projectPath] = await HomeFeed(runner: runner).openPullRequests(of: projectPath, limit: limit) ?? known
    }

    /// The ways to make a worktree for the project. **Pull Request** needs an open pull request.
    func newWorktreeModes(projectPath: String) -> [NewWorktreeMode] {
        NewWorktreeMode.allCases.filter { $0 != .pullRequest || !(openPullRequests[projectPath] ?? []).isEmpty }
    }

    /// Fetches, then moves the branch of `target` forward to its upstream branch.
    func update(_ target: EditorTarget) async {
        do {
            try await gitSync.fetch(projectPath: target.projectPath)
            try await gitSync.update(target)
        } catch {
            errorMessage = error.localizedDescription
        }
        branchSyncs[target.path] = await gitSync.status(of: target)
    }

    /// Switches the folder of `target` to `branch`. The scan then reads the new branch.
    func switchBranch(of target: EditorTarget, to branch: String) async {
        do {
            try await gitSync.switchBranch(of: target, to: branch)
        } catch {
            errorMessage = error.localizedDescription
            return
        }
        await refresh()
    }

    /// Pushes the branch of `target`. A branch without an upstream branch gets one on `origin`.
    func push(_ target: EditorTarget) async {
        do {
            try await gitSync.push(target, hasUpstream: branchSyncs[target.path] != nil)
        } catch {
            errorMessage = error.localizedDescription
        }
        await refreshSync(of: target)
    }

    /// Counts the commits of the branch against its upstream branch again, without a fetch. Git reads only the folder.
    func refreshSync(of target: EditorTarget) async {
        branchSyncs[target.path] = await gitSync.status(of: target)
    }

    /// Fetches, then brings the branch of `target` up to date with the main branch with `action`.
    func sync(_ target: EditorTarget, with main: String, _ action: MainSyncAction) async {
        do {
            try await gitSync.fetch(projectPath: target.projectPath)
            try await gitSync.sync(target, with: main, action)
        } catch {
            errorMessage = error.localizedDescription
        }
        branchSyncs[target.path] = await gitSync.status(of: target)
    }

    /// Reads the changed files of the folders of the last scan now, and again when a file in the workspace folder changes.
    func watchWorkspace() {
        guard let snapshot else { return }
        if workspaceWatcher?.path != snapshot.rootPath {
            workspaceWatcher = FolderWatcher(path: snapshot.rootPath) { [weak self] paths in
                Task { @MainActor in
                    guard let self, let folders = self.snapshot?.folders(changedBy: paths) else { return }
                    await self.readChangedFiles(of: folders)
                }
            }
        }
        Task { await readChangedFiles(of: Set(snapshot.folderPaths)) }
    }

    /// Reads the changed files of all folders every 10 seconds too, because macOS can leave out reports,
    /// and a worktree can be outside the workspace folder.
    func watchChangedFiles() {
        Task { [weak self] in
            while true {
                if let self { await self.readChangedFiles(of: Set(self.snapshot?.folderPaths ?? [])) }
                try? await Task.sleep(for: .seconds(10))
            }
        }
    }

    /// Reads the folders at the same time. A folder that changes during a read waits for the next one, so an old result never wins.
    private func readChangedFiles(of folders: Set<String>) async {
        foldersToRead.formUnion(folders)
        guard !readsChangedFiles else { return }
        readsChangedFiles = true
        defer { readsChangedFiles = false }
        let changes = WorkingChanges(runner: runner)
        while !foldersToRead.isEmpty {
            let paths = foldersToRead
            foldersToRead = []
            await withTaskGroup(of: Void.self) { group in
                for path in paths {
                    group.addTask { await self.noteChanges(try? await changes.files(in: path), in: path) }
                }
            }
        }
    }

    /// Keeps the number of the changed files and the largest ones for the sidebar. `files` is `nil` when git failed.
    /// Returns the files in the order of the sidebar, so that each list of them has the same order.
    @discardableResult
    func noteChanges(_ files: [ChangedFile]?, in path: String) async -> [ChangedFile] {
        let sorted = (try? await WorkingChanges(runner: runner).largestFirst(files ?? [], in: path)) ?? files ?? []
        changedFileCounts[path] = files?.count
        largestChanges[path] = Array(sorted.prefix(WorkingChanges.largestLimit))
        return sorted
    }

    /// Selects the folder and shows its changes in **Git**, with `file` or else the first file.
    func showChanges(of target: EditorTarget, file: ChangedFile.ID?) {
        selectedPath = target.path
        terminals.showGit(path: target.path, commit: WorkingChanges.id, file: file)
    }

    /// Reads the pictures of the authors in the project of the folder in `path`, if it is on GitHub.
    func loadCommitAvatars(path: String) async {
        guard let projectPath = snapshot?.target(withPath: path)?.projectPath,
              let remote = snapshot?.projects.first(where: { $0.path == projectPath })?.remote else { return }
        let avatars = await CommitAvatars(runner: runner).load(of: remote)
        commitAvatars.merge(avatars) { $1 }
    }

    /// The picture of the author of `commit`, if the app knows it.
    func avatar(of commit: Commit) -> URL? { avatar(email: commit.email) }

    /// The picture of the person who made a pull request, or the last commit of a branch.
    func avatar(of change: RecentChange) -> URL? {
        change.kind == .branch ? avatar(email: change.email) : change.author.flatMap(CommitAvatars.url(login:))
    }

    private func avatar(email: String?) -> URL? {
        email.flatMap { CommitAvatars.url(email: $0) ?? commitAvatars[$0.lowercased()] }
    }
}
