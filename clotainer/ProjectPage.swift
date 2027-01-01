import AppKit
import SwiftUI
import WorkspaceCore

/// The page of a git project with worktrees: its worktrees, the open pull requests without a worktree, and the history
/// of the main checkout. It starts no container.
struct ProjectPage: View {
    @Environment(\.theme) private var theme
    @Environment(AppModel.self) private var model
    let project: Project
    @State private var historyMessage: String?

    private var content: OverviewContent { model.overviews[project.path] }

    var body: some View {
        CardPage {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 16) {
                    PageIcon(systemImage: "folder")
                    VStack(alignment: .leading, spacing: 8) {
                        Text(project.name).font(.title.weight(.semibold)).lineLimit(1)
                        FolderLine(path: project.path)
                        if let remote = project.remote { RemoteLine(remote: remote) }
                        if model.context(of: project) != nil { ProjectSummary(project: project) }
                    }
                }
                NewWorktreeButtons(project: project)
            }
            .padding(.bottom, 8)
            TasksCard(project: project).environment(\.cardName, "tasks")
            worktreesCard.environment(\.cardName, "worktrees")
            CardRows(rows: [[.branches], [.pullRequests]]) {
                BranchesCard(project: project).environment(\.cardName, "branches")
                PullRequestsCard(project: project).environment(\.cardName, "pullRequests")
            }
            // Git of the project page, not of the main checkout: a selection of the main checkout starts its container.
            HistoryCard(path: project.path, branch: project.mainCheckout.branch, commits: content.commits, message: historyMessage, open: { hash in
                model.terminals.showProjectGit(path: project.path, commit: hash)
            }, showAll: {
                model.terminals.showProjectGit(path: project.path, commit: nil)
            })
            .environment(\.cardName, "history")
            sandboxCard.environment(\.cardName, "sandbox")
            DiskSpaceCard(projects: [project]).environment(\.cardName, "diskSpace")
        }
        .showsCommitDetails()
        .readsHistory(of: project.path, model: model, into: model.overviewCommits(project.path), message: $historyMessage)
    }

    /// The **Sandbox** card in the overview of a folder has the network and the other settings, and the **Container** card the memory.
    private var sandboxCard: some View {
        CardStack(spacing: 12) {
            CardHeader("Default Sandbox for New Worktrees", systemImage: "lock.shield") {
                SelectedSandbox(runtime: model.settings.runtime(projectPath: project.path))
            }
            Text("New Worktree selects this sandbox first. The folders that the project has now stay where they are.")
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            SandboxOptions(projectPath: project.path, selected: model.settings.runtime(projectPath: project.path)) {
                model.settings.setDefaultRuntime($0, for: project)
            }
        }
        .card()
    }

    private var worktreesCard: some View {
        CardStack(spacing: 12) {
            CardHeader("Worktrees", systemImage: "arrow.triangle.branch") { EmptyView() }
            ForEach(Array(([project.mainCheckout] + project.worktrees).enumerated()), id: \.element.id) { index, target in
                if index > 0 { Divider() }
                Button { model.selectedPath = target.path } label: {
                    HStack(spacing: 12) {
                        IconBadge(systemImage: target.kind == .mainCheckout ? "folder" : "arrow.triangle.branch", color: .secondary)
                        Text(target.name).fontWeight(.medium).lineLimit(1)
                        Text(target.branch ?? "detached").chip()
                        if let sync = model.branchSyncs[target.path], !sync.label.isEmpty {
                            Text(sync.label).monospacedDigit().chip(theme.accent)
                        }
                        Spacer()
                        Image(systemName: "chevron.right").foregroundStyle(.tertiary)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help("Show the folder \(target.name)")
            }
        }
        .card()
    }
}
