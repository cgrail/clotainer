import SwiftUI
import WorkspaceCore

/// A path in one line: a click on a parent goes there, and the last name is where the user is.
struct Breadcrumbs: View {
    let parents: [String]
    let current: String
    /// Gets the index of the parent.
    let open: (Int) -> Void

    var body: some View {
        HStack(spacing: 6) {
            ForEach(Array(parents.enumerated()), id: \.offset) { index, name in
                Button(name) { open(index) }
                    .buttonStyle(.cardAction)
                    .help("Show \(name)")
                Image(systemName: "chevron.right").imageScale(.small).foregroundStyle(.tertiary).accessibilityHidden(true)
            }
            Text(current).fontWeight(.semibold)
        }
        .lineLimit(1)
    }
}

/// The bar over a sub view, like **Chat**: where the user is, and the way to the pages above.
struct SubViewBar: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if let path = model.subViewPath {
            Breadcrumbs(parents: path.parents.map(\.title), current: path.title) { model.showOverview(of: path.parents[$0].selection) }
                .font(.callout)
                .padding(.horizontal, Metrics.pagePadding)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.bar)
                .overlay(alignment: .bottom) { Divider() }
        }
    }
}

extension AppModel {
    /// The sub view that shows and the pages above it, or `nil` on a main view. Its order is the order of the views in `EditorArea`.
    var subViewPath: (parents: [Breadcrumb], title: String)? {
        let home = [Breadcrumb(title: "Home", selection: Self.homeSelection)]
        func parents(_ selection: String?) -> [Breadcrumb] {
            let found = selection.flatMap { snapshot?.breadcrumbs(forSelection: $0) } ?? []
            return found.isEmpty ? home : found
        }
        if showsPrerequisites { return (home, "Before You Start") }
        if let request = newWorktreeRequest {
            // The menu of a project in the sidebar opens the form also when another row is selected.
            let project = snapshot?.projects.first { $0.path == request.projectPath }
            return (parents(project?.selection), "New Worktree")
        }
        if showsCloneProject { return (home, pendingClone?.address == nil ? "Clone from GitHub" : "Clone a Repository") }
        if let editedGroup {
            let saved = settings.groups.first { $0.id == editedGroup.id }
            return (parents(saved?.target(projects: []).path), saved == nil ? "New Group" : "Edit Group")
        }
        if let settingsPage { return ([Breadcrumb(title: "Settings", selection: Self.settingsSelection)], settingsPage.title) }
        if shownNetworkAccessPath != nil { return (parents(selectedPath), "Network Access") }
        if shownChatTask != nil { return (parents(selectedPath), "Chat") }
        if shownFolderSizesPath != nil { return (parents(selectedPath), "Folder Sizes") }
        if shownView == .network { return (parents(selectedPath), "Network") }
        return nil
    }

    /// Shows the main view of a sidebar row, also when a sub view of the row shows.
    func showOverview(of selection: String) {
        // A new selection can start the editor of the folder, so the same folder is not selected again.
        if selectedPath ?? Self.homeSelection != selection { selectedPath = selection } else { closeSubViews() }
        show(.overview)
    }
}
