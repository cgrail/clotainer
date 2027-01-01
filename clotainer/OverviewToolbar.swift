import SwiftUI
import WorkspaceCore

/// The actions of **Overview** in one row: the state of the branch, **Fetch**, **Push** and the button of the main branch,
/// then **Folder Sizes** and **Open on Mac**, and at the right the buttons for a new worktree.
/// In a narrow window, the actions in the middle move into the **…** menu, and then the buttons show only their icons.
struct OverviewToolbar: View {
    @Environment(AppModel.self) private var model
    let target: EditorTarget
    /// `nil` when git cannot compare the branch.
    let status: MainStatus?
    /// `false` while `status` is the one of the last time.
    let isLoaded: Bool
    /// The project when `target` is its only folder. The row then has the buttons for a new worktree.
    let mergedProject: Project?
    @Binding var isSyncing: Bool
    /// Reads the status again after an action.
    let reload: () async -> Void
    // Here and not in the buttons: a new width of the window makes new buttons.
    @State private var isFetching = false
    @State private var isPushing = false
    @State private var apps: [MacApp] = []

    private enum Fit { case all, menu, icons, onlyIcons }

    private static let utilities: [PageItem] = [.folderSizes, .openOnMac]
    private var buttons: [PageItem] { model.settings.pageLayout.shownItems(in: .overviewButtons) }
    private var utilities: [PageItem] { buttons.filter(Self.utilities.contains) }
    private var worktreeItems: [PageItem] {
        mergedProject == nil ? [] : model.settings.pageLayout.shownItems(in: .worktreeButtons)
    }

    var body: some View {
        ViewThatFits(in: .horizontal) {
            row(.all)
            row(.menu)
            row(.icons)
            row(.onlyIcons)
        }
        .frame(maxWidth: .infinity, minHeight: Metrics.toolbarHeight, alignment: .leading)
        .task(id: target.path) { apps = MacApp.installed(for: target.path) }
    }

    private func row(_ fit: Fit) -> some View {
        HStack(spacing: Metrics.groupGap) {
            SyncStatusView(projectPath: target.projectPath, status: status, isLoaded: isLoaded, isFetching: isFetching)
            HStack(spacing: Metrics.itemGap) {
                ForEach(buttons.filter { !Self.utilities.contains($0) }, id: \.self, content: syncButton)
            }
            .iconOnly(fit == .icons || fit == .onlyIcons)
            .fixedSize()
            if !utilities.isEmpty {
                Divider().frame(height: 24)
                if fit == .all {
                    HStack(spacing: 4) { ForEach(utilities, id: \.self, content: utilityButton) }.buttonStyle(.quiet).fixedSize()
                } else {
                    moreMenu
                }
            }
            Spacer(minLength: 0)
            if let mergedProject {
                NewWorktreeButtons(project: mergedProject, items: worktreeItems)
                    .iconOnly(fit == .onlyIcons)
                    .fixedSize()
            }
        }
    }

    @ViewBuilder
    private func syncButton(_ item: PageItem) -> some View {
        switch item {
        case .fetch: FetchButton(target: target, isFetching: $isFetching, reload: reload)
        case .push:
            // **New Branch** is the main action. Without it, **Push** is.
            if target.branch != nil { PushButton(target: target, isPrimary: !worktreeItems.contains(.newBranch), isPushing: $isPushing) }
        case .mainBranch:
            if let status {
                MainSyncButtons(target: target, status: status, isSyncing: $isSyncing, reload: reload).disabled(!isLoaded)
            }
        default: EmptyView()
        }
    }

    @ViewBuilder
    private func utilityButton(_ item: PageItem) -> some View {
        if item == .folderSizes {
            Button(item.title, systemImage: "square.grid.3x3") { model.folderSizesPath = target.path }
                .help("See what uses the disk space")
        } else {
            Menu { appButtons } label: { MenuLabel(title: item.title, systemImage: "macwindow") }
                .menuIndicator(.hidden)
                .disabled(apps.isEmpty)
                .help("Open the folder in an app on the Mac, outside the sandbox")
        }
    }

    private var moreMenu: some View {
        Menu {
            ForEach(utilities, id: \.self) { item in
                if item == .folderSizes {
                    Button(item.title, systemImage: "square.grid.3x3") { model.folderSizesPath = target.path }
                } else {
                    Menu(item.title, systemImage: "macwindow") { appButtons }.disabled(apps.isEmpty)
                }
            }
        } label: {
            Image(systemName: "ellipsis")
        }
        .menuIndicator(.hidden)
        .buttonStyle(.quiet)
        .fixedSize()
        .help("More actions")
        .accessibilityLabel("More")
    }

    private var appButtons: some View {
        ForEach(apps, id: \.self) { app in
            Button(app.title) { model.open(target, in: app) }
        }
    }
}

private extension View {
    /// Hides the titles of the buttons. VoiceOver still reads them.
    @ViewBuilder
    func iconOnly(_ isOn: Bool) -> some View {
        if isOn { labelStyle(.iconOnly) } else { labelStyle(.titleAndIcon) }
    }
}

/// How the branch stands against the main branch of the remote, and the time of the last fetch.
private struct SyncStatusView: View {
    @Environment(\.theme) private var theme
    let projectPath: String
    let status: MainStatus?
    let isLoaded: Bool
    let isFetching: Bool

    var body: some View {
        HStack(spacing: 10) {
            icon.font(.title2).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).fontWeight(.semibold).truncationMode(.middle)
                // Counts the time since the last fetch up every second.
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    Text(isFetching ? "Fetching…" : GitSync.lastFetchText(GitSync.lastFetch(projectPath: projectPath), now: context.date))
                        .font(.caption).monospacedDigit().foregroundStyle(.secondary)
                }
            }
            .lineLimit(1)
        }
        // A long branch name must not push the buttons out of the row.
        .frame(maxWidth: 260, alignment: .leading)
        .help(title)
        .accessibilityElement(children: .combine)
    }

    private var title: String {
        status.map { $0.sync.title(against: $0.main) } ?? (isLoaded ? "No remote branch to compare" : "Reading the branch…")
    }

    @ViewBuilder private var icon: some View {
        if let sync = status?.sync {
            if sync.isUpToDate {
                symbol("checkmark.circle.fill", theme.success)
            } else if sync.behind > 0 {
                symbol(sync.ahead > 0 ? "arrow.up.arrow.down.circle.fill" : "arrow.down.circle.fill", theme.warning)
            } else {
                symbol("arrow.up.circle.fill", .secondary)
            }
        } else {
            Image(systemName: "circle.dashed").foregroundStyle(.secondary)
        }
    }

    private func symbol(_ name: String, _ color: Color) -> some View {
        Image(systemName: name).symbolRenderingMode(.palette).foregroundStyle(.white, color)
    }
}
