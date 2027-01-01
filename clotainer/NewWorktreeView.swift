import SwiftUI
import WorkspaceCore

/// What the new worktree checks out.
enum NewWorktreeMode: String, CaseIterable, Identifiable {
    case newBranch = "New Branch"
    case existingBranch = "Existing Branch"
    case pullRequest = "Pull Request"

    var id: Self { self }

    var menuTitle: String {
        switch self {
        case .newBranch: return "New Branch…"
        case .existingBranch: return "Check Out Branch…"
        case .pullRequest: return "Check Out Pull Request…"
        }
    }

    var systemImage: String {
        switch self {
        case .newBranch: return "plus"
        case .existingBranch: return "arrow.triangle.branch"
        case .pullRequest: return "arrow.triangle.pull"
        }
    }

    /// The name of the button in the settings of **Overview**.
    var pageItem: PageItem {
        switch self {
        case .newBranch: return .newBranch
        case .existingBranch: return .checkOutBranch
        case .pullRequest: return .checkOutPullRequest
        }
    }

    /// The tooltip of the button.
    var detail: String {
        switch self {
        case .newBranch: return "Start a branch in a new worktree"
        case .existingBranch: return "Open a branch in a new worktree"
        case .pullRequest: return "Open a pull request in a new worktree"
        }
    }
}

/// Opens **New Worktree** for one project.
struct NewWorktreeRequest: Identifiable {
    let projectPath: String
    let mode: NewWorktreeMode
    var id: String { projectPath + mode.rawValue }
}

/// **New Worktree**, a sub view: a new branch, a branch or a pull request of a project in a new worktree, and its sandbox.
struct NewWorktreeView: View {
    @Environment(\.theme) private var theme
    @Environment(AppModel.self) private var model

    @State private var projectPath: String
    @State private var mode: NewWorktreeMode
    @State private var branch = ""
    @State private var baseRef = "main"
    @State private var pullRequest: Int?
    /// The pull requests that GitHub found for a filter.
    @State private var found: (filter: String, author: String?, pullRequests: [PullRequest]) = ("", nil, [])
    /// Shows only the pull requests of this person. `nil` shows all.
    @State private var author: String?
    /// The list has all open pull requests when GitHub gives fewer than this.
    @State private var pullRequestLimit = AppModel.pullRequestPage
    @State private var branches: [String] = []
    /// Where the new worktree runs. `nil` until the user selects it: the runtime of the project.
    @State private var runtime: FolderRuntime?
    @State private var isWorking = false
    @State private var message: String?

    init(projectPath: String, mode: NewWorktreeMode) {
        _projectPath = State(initialValue: projectPath)
        _mode = State(initialValue: mode)
    }

    private var projects: [Project] { model.snapshot?.projects ?? [] }
    private var project: Project? { projects.first { $0.path == projectPath } }
    private var openPullRequests: [PullRequest] { model.openPullRequests[projectPath] ?? [] }
    private var nameError: WorktreePlanError? {
        mode == .newBranch ? WorktreePlanner.newBranchError(branch, existing: branches) : nil
    }
    private var branchForFolder: String {
        mode == .pullRequest ? pullRequest.map(GitSync.pullRequestBranch) ?? "" : branch
    }

    var body: some View {
        VStack(spacing: 0) {
            GeometryReader { geometry in
                ScrollView {
                    VStack(alignment: .leading, spacing: Metrics.cardGap) {
                        PageHeader("New Worktree", systemImage: "arrow.triangle.branch").padding(.bottom, Metrics.groupGap - Metrics.cardGap)
                        // The list takes the free height, so the page scrolls only in a small window.
                        checkOutCard.fixedSize(horizontal: false, vertical: mode == .newBranch)
                        sandboxCard.fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(Metrics.pagePadding)
                    .frame(maxWidth: 1200)
                    .frame(maxWidth: .infinity, minHeight: geometry.size.height, alignment: .top)
                }
            }
            Divider()
            footer
        }
        .background(theme.cardPage)
        .onAppear {
            if project == nil, let first = projects.first { projectPath = first.path }
        }
        .task(id: projectPath) {
            // The known branches show at once. GitHub and the fetch take longer.
            if let project { branches = await model.branches(of: project) }
            await model.loadPullRequests(of: projectPath)
            // A project without open pull requests has no Pull Request mode.
            if !model.newWorktreeModes(projectPath: projectPath).contains(mode) { mode = .newBranch }
            await fetchBranches()
        }
        .onChange(of: mode) { branch = "" }
        .onChange(of: projectPath) {
            runtime = nil
            // The selection is from the lists of the project before. A typed name of a new branch stays.
            if mode != .newBranch { branch = "" }
            pullRequest = nil
            author = nil
            pullRequestLimit = AppModel.pullRequestPage
            branches = []
        }
    }

    private var checkOutCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            SettingRow("Project", systemImage: "folder") {
                Picker("Project", selection: $projectPath) {
                    ForEach(projects) { project in
                        Text(project.name).tag(project.path)
                    }
                }
                .labelsHidden()
                .fixedSize()
            }
            SettingRow("Check Out", systemImage: "arrow.triangle.branch") {
                Picker("Check Out", selection: $mode) {
                    ForEach(model.newWorktreeModes(projectPath: projectPath)) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()
            }
            switch mode {
            case .newBranch:
                SettingRow("Branch") { textField("Branch", text: $branch, prompt: "feature1") }
                SettingRow("Start from") { textField("Start from", text: $baseRef, prompt: "main") }
            case .existingBranch:
                FilteredList(prompt: "Filter branches", id: \.self,
                             selection: Binding(get: { branch }, set: { branch = $0 ?? "" }),
                             emptyText: "No branches",
                             items: { BranchFilter.branches(branches, matching: $0) },
                             row: { Text($0).lineLimit(1).help($0) })
                    .id(projectPath)
            case .pullRequest:
                SettingRow("Author", systemImage: "person") {
                    Picker("Author", selection: $author) {
                        Text("Everyone").tag(String?.none)
                        Text("Me").tag(Optional(PullRequest.me))
                        Divider()
                        ForEach(PullRequest.authors(of: openPullRequests), id: \.self) { Text($0).tag(Optional($0)) }
                    }
                    .labelsHidden()
                    .fixedSize()
                    .help("The authors of the pull requests in the list. For another person, type author:name in the search field.")
                }
                FilteredList(prompt: "Search by number, title, author or branch", id: \.number, selection: $pullRequest,
                             emptyText: "No pull requests", scope: author ?? "",
                             loadMore: openPullRequests.count >= pullRequestLimit ? loadMorePullRequests : nil,
                             search: searchPullRequests,
                             items: shownPullRequests,
                             row: pullRequestRow)
                    .id(projectPath)
            }
        }
        .card()
    }

    private func textField(_ title: String, text: Binding<String>, prompt: String) -> some View {
        TextField(title, text: text, prompt: Text(prompt)).labelsHidden().textFieldStyle(.roundedBorder).frame(maxWidth: 400)
    }

    private var sandboxCard: some View {
        let projectRuntime = model.settings.runtime(projectPath: projectPath)
        return VStack(alignment: .leading, spacing: 12) {
            CardHeader("Sandbox", systemImage: "lock.shield") { EmptyView() }
            Text("Where VS Code, the terminal and the agents of the new worktree run. Change it later in its Overview.")
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            SandboxOptions(projectPath: projectPath, selected: runtime ?? projectRuntime, projectRuntime: projectRuntime) { runtime = $0 }
        }
        .card()
    }

    /// Stays at the bottom of the window, like the buttons of a dialog.
    private var footer: some View {
        HStack(spacing: 12) {
            if let message = nameError?.localizedDescription ?? message {
                Text(message).foregroundStyle(theme.danger).lineLimit(3).textSelection(.enabled).help(message)
            } else if let project, !branchForFolder.isEmpty {
                Label("worktrees/" + WorktreePlanner.folderName(project: project.name, branch: branchForFolder), systemImage: "folder")
                    .foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                    .help("The folder of the new worktree")
            }
            Spacer()
            if isWorking { ProgressView().controlSize(.small) }
            Button("Cancel") { model.closeSubView() }
                .keyboardShortcut(.cancelAction)
                .disabled(isWorking)
            Button("Create") { create() }
                .keyboardShortcut(.defaultAction)
                .buttonStyle(.filled)
                .disabled(project == nil || branchForFolder.isEmpty || nameError != nil || isWorking)
        }
        .padding(.horizontal, Metrics.pagePadding)
        .padding(.vertical, 12)
        .frame(maxWidth: 1200)
        .frame(maxWidth: .infinity)
        .background(.bar)
    }

    /// Looks like a pull request on **Home**. A click selects it.
    private func pullRequestRow(_ pullRequest: PullRequest) -> some View {
        let login = pullRequest.author.login
        return HStack(spacing: 12) {
            // Green is hard to see on the selection color.
            RowIcon(systemImage: "arrow.triangle.pull", color: pullRequest.number == self.pullRequest ? theme.onSelection : theme.success)
            Avatar(name: login, url: CommitAvatars.url(login: login), size: 24)
            VStack(alignment: .leading, spacing: 2) {
                Text("#\(String(pullRequest.number)) \(pullRequest.title)").fontWeight(.medium).lineLimit(1).help(pullRequest.title)
                Text(login + " · " + pullRequest.headRefName).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer()
            Text(Age.text(of: pullRequest.createdAt)).foregroundStyle(.secondary)
        }
    }

    private func shownPullRequests(_ filter: String) -> [PullRequest] {
        PullRequest.matching(filter, author: author, in: openPullRequests,
                             found: filter == found.filter && author == found.author ? found.pullRequests : [])
    }

    private func loadMorePullRequests() async {
        pullRequestLimit = openPullRequests.count + AppModel.pullRequestPage
        await model.loadPullRequests(of: projectPath, more: AppModel.pullRequestPage)
    }

    /// Finds pull requests that the list does not have. A number also selects its pull request.
    private func searchPullRequests(_ filter: String) async {
        let result = await HomeFeed(runner: model.runner).searchPullRequests(of: projectPath, filter: filter, author: author)
        guard !Task.isCancelled else { return }
        found = (filter, author, result)
        if PullRequest.number(in: filter) != nil { pullRequest = result.first?.number }
    }

    /// Fetches and shows the new remote branches too.
    private func fetchBranches() async {
        guard let project else { return }
        try? await model.gitSync.fetch(projectPath: project.path)
        branches = await model.branches(of: project)
    }

    private func create() {
        guard let project else { return }
        isWorking = true
        message = nil
        Task {
            do {
                switch mode {
                case .newBranch:
                    try await model.createWorktree(project: project, branch: branch, createBranch: true, baseRef: baseRef, runtime: runtime)
                case .existingBranch:
                    try await model.createWorktree(project: project, branch: branch, createBranch: false, baseRef: nil, runtime: runtime)
                case .pullRequest:
                    guard let number = pullRequest else { break }
                    try await model.createPullRequestWorktree(project: project, number: number, runtime: runtime)
                }
            } catch {
                message = error.localizedDescription
            }
            isWorking = false
        }
    }
}
