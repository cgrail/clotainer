import AppKit
import SwiftUI
import WorkspaceCore

/// The start page: the newest GitHub projects that are not cloned, the last commits of each project,
/// and the newest branches and pull requests of all projects.
struct HomeView: View {
    @Environment(\.theme) private var theme
    @Environment(AppModel.self) private var model
    @State private var isRefreshing = false
    /// `true` while the page reads its lists. It shows the last ones until then.
    @State private var isLoading = false
    /// Counts the clicks on Refresh, so that the page reads its lists again.
    @State private var reloads = 0
    /// How many projects **Projects on GitHub** shows. **Show More** adds 10.
    @State private var shownGitHubProjects = 3
    /// `true` while the cards have bars to move and hide them.
    @State private var isEditing = false

    var body: some View {
        let projects = model.snapshot?.projects ?? model.home.projects
        let gitHubProjects = model.workspaceRootPath.map {
            GitHubProjects.newest(model.home.repositories ?? [], notIn: model.clonedPaths, rootPath: $0, limit: .max)
        } ?? []
        ScrollViewReader { proxy in
            TimelineView(.periodic(from: .now, by: 30)) { context in
                CardPage(section: .homeCards) {
                    header
                    if isEditing { HiddenPageItems(section: .homeCards, available: PageSection.homeCards.items) }
                    CardOrder(items: model.settings.pageLayout.shownItems(in: .homeCards)) { shown in
                        ForEach(shown, id: \.self) { item in
                            // An empty card takes no space, so the bar is not in a stack with it. The bar is closer to its own card.
                            if isEditing { PageItemBar(item: item, section: .homeCards, shown: shown).cardPlace(item).padding(.bottom, -4) }
                            card(item, projects: projects, gitHubProjects: gitHubProjects, now: context.date)
                                .id(item)
                                .environment(\.cardName, item.rawValue)
                                .disabled(isEditing)
                                .cardPlace(item)
                        }
                    }
                }
            }
            .task(id: model.scrollsToDiskSpace) {
                guard model.scrollsToDiskSpace else { return }
                // The cards need a layout before the page can scroll.
                await Task.yield()
                withAnimation { proxy.scrollTo(PageItem.diskSpace, anchor: .top) }
                model.scrollsToDiskSpace = false
            }
        }
        .showsCommitDetails()
        .task(id: projects.map(\.path) + [String(model.snapshot == nil), String(model.fetchCount), String(reloads)]) {
            // Before the first scan, the projects are the saved ones.
            guard model.snapshot != nil else { return }
            while !Task.isCancelled {
                isLoading = true
                var content = await HomeFeed(runner: model.runner).content(of: projects, old: model.home)
                // A canceled load has no full lists.
                guard !Task.isCancelled else { return }
                // The Disk Space card can write its new sizes during the load.
                content.disk = model.home.disk
                model.home = content
                isLoading = false
                async let liveMap: Void = loadLiveMap()
                await loadAvatars(of: projects)
                await liveMap
                // Each project asks GitHub for its pull requests, so read less often than the history.
                try? await Task.sleep(for: .seconds(120))
            }
        }
    }

    @ViewBuilder
    private func card(_ item: PageItem, projects: [Project], gitHubProjects: [GitHubRepository], now: Date) -> some View {
        switch item {
        case .liveMap: LiveMapCard(repositories: model.home.liveRepositories ?? [], now: now)
        case .gitHubProjects:
            // The card shows before GitHub answers, so the page does not jump when the list comes.
            if model.workspaceRootPath != nil { gitHubCard(gitHubProjects, now: now) }
        case .cloneAddress:
            if model.workspaceRootPath != nil { CloneAddressCard() }
        case .projects:
            // The title collapses all projects together: one short card would leave a hole in its row.
            let header = CardHeader(item.title, systemImage: "folder", count: projects.count) { EmptyView() }
            VStack(spacing: 12) {
                if isCollapsed(.projects) {
                    header.card()
                } else {
                    header.padding(.horizontal, 20).padding(.top, 8)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 360), spacing: 12)], spacing: 12) {
                        ForEach(projects) { projectCard($0) }
                    }
                    .environment(\.cardName, nil)
                }
            }
        case .recentChanges:
            if !model.home.changes.isEmpty { recentCard(now: now) }
        case .diskSpace:
            if !projects.isEmpty { DiskSpaceCard(projects: projects, showsUnused: true) }
        default: EmptyView()
        }
    }

    private func isCollapsed(_ item: PageItem) -> Bool { model.settings.pageLayout[isCollapsed: item.rawValue] }

    /// GitHub needs some seconds for it, so the other lists do not wait. Without an answer, the last map stays.
    private func loadLiveMap() async {
        guard model.settings.pageLayout[.liveMap] else { return }
        let picked = UserDefaults.standard.string(forKey: LiveMapCard.pickedKey) ?? ""
        guard let repositories = await LiveRepositories(runner: model.runner).load(picked: picked, old: model.home.liveRepositories ?? []),
              !Task.isCancelled else { return }
        model.home.liveRepositories = repositories
    }

    /// Asks GitHub only for the projects that show an author without a known picture.
    private func loadAvatars(of projects: [Project]) async {
        for project in projects where !Task.isCancelled {
            guard (model.home.commits[project.path] ?? []).contains(where: { model.avatar(of: $0) == nil })
                || model.home.changes.contains(where: { $0.projectPath == project.path && $0.kind == .branch && model.avatar(of: $0) == nil })
            else { continue }
            await model.loadCommitAvatars(path: project.path)
        }
    }

    private var header: some View {
        HStack(spacing: 16) {
            PageIcon(systemImage: "house")
            HStack(spacing: 10) {
                Text("Home").font(.title.weight(.semibold))
                PageEditButton(isEditing: $isEditing)
            }
            Spacer()
            if model.settings.pageLayout[.refresh] { refreshButton.frame(maxWidth: 400) }
        }
        .padding(.bottom, 8)
    }

    private var refreshButton: some View {
        ActionCardButton(systemImage: "arrow.clockwise", title: isRefreshing || isLoading ? "Refreshing…" : "Refresh",
                         detail: "Fetch all projects, and update the branches without own commits",
                         isBusy: isRefreshing || isLoading) {
            isRefreshing = true
            Task {
                await model.fetchAll(updatesBranches: true)
                reloads += 1
                isRefreshing = false
            }
        }
    }

    private func recentCard(now: Date) -> some View {
        CardStack(spacing: 12) {
            CardHeader("Recent branches and pull requests", systemImage: "clock") { EmptyView() }
            ForEach(Array(model.home.changes.enumerated()), id: \.element.id) { index, change in
                if index > 0 { Divider() }
                HStack(spacing: 12) {
                    changeLabel(change)
                    Spacer()
                    Text(Age.text(of: change.date, now: now)).foregroundStyle(.secondary)
                }
            }
        }
        .card()
    }

    /// The newest GitHub projects that the account made or worked on, and that are not cloned.
    private func gitHubCard(_ all: [GitHubRepository], now: Date) -> some View {
        let shown = all.prefix(shownGitHubProjects)
        return CardStack(spacing: 12) {
            CardHeader("Projects on GitHub", systemImage: "icloud.and.arrow.down") {
                HStack(spacing: 16) {
                    if all.count > shown.count, !isCollapsed(.gitHubProjects) {
                        Button("Show More") { shownGitHubProjects += 10 }
                    }
                    Button("Search…") { model.showsCloneProject = true }
                        .help("Search all your repositories and the ones of your organizations in Clone from GitHub")
                }
                .buttonStyle(.cardAction)
            }
            if shown.isEmpty {
                Text(model.home.repositories != nil ? "No projects to clone. The app reads them with the GitHub CLI." : "Loading…")
                    .foregroundStyle(.secondary)
            }
            ForEach(Array(shown.enumerated()), id: \.element.id) { index, repository in
                if index > 0 { Divider() }
                HStack(spacing: 12) {
                    IconBadge(systemImage: repository.isPrivate ? "lock" : "book.closed", color: .secondary)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(repository.nameWithOwner).fontWeight(.medium).lineLimit(1)
                        Text(repository.description ?? "")
                            .foregroundStyle(.secondary).lineLimit(1)
                        if let pushedAt = repository.pushedAt {
                            Text(Age.text(of: pushedAt, now: now)).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                    Button("Clone…") { model.showClone(repository) }
                        .help("Show the options of the project, then clone it into the workspace folder")
                }
            }
        }
        .card()
    }

    /// The last commits of the main branch of a project. A click on a commit shows it in **Git**.
    private func projectCard(_ project: Project) -> some View {
        CardStack(spacing: 12) {
            CardHeader(project.name, systemImage: "folder") {
                HStack(spacing: 16) {
                    Button("Open") { model.selectedPath = project.selection }
                        .buttonStyle(.cardAction)
                        .help("Show the project")
                    if model.home.commits[project.path]?.isEmpty == false { ShowAllButton { showGit(of: project, commit: nil) } }
                }
                .fixedSize()
            }
            let projectCommits = model.home.commits[project.path] ?? []
            if projectCommits.isEmpty {
                Text(model.home.commits[project.path] == nil ? "Loading…" : "No commits yet.").foregroundStyle(.secondary)
            }
            CommitGraphList(commits: projectCommits, path: project.path, showsOneRef: true) { showGit(of: project, commit: $0) }
        }
        .card()
    }

    private func showGit(of project: Project, commit: String?) {
        model.selectedPath = project.selection
        if project.onlyFolder == nil {
            model.terminals.showProjectGit(path: project.path, commit: commit)
        } else {
            model.terminals.showGit(path: project.path, commit: commit)
        }
    }

    @ViewBuilder
    private func changeLabel(_ change: RecentChange) -> some View {
        let isBranch = change.kind == .branch
        IconBadge(systemImage: isBranch ? "arrow.triangle.branch" : "arrow.triangle.pull", color: isBranch ? .secondary : theme.success)
        if let author = change.author { Avatar(name: author, url: model.avatar(of: change), size: 30) }
        VStack(alignment: .leading, spacing: 2) {
            if case .pullRequest(let number, let url) = change.kind {
                Button("#\(String(number)) \(change.title)") { NSWorkspace.shared.open(url) }
                    .buttonStyle(.link)
                    .lineLimit(1)
            } else {
                Text(change.title).fontWeight(.medium).lineLimit(1)
            }
            Text([(change.projectPath as NSString).lastPathComponent, change.author].compactMap { $0 }.joined(separator: " · "))
                .foregroundStyle(.secondary).lineLimit(1)
        }
    }
}
