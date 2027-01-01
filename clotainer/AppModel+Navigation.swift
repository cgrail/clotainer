import SwiftUI
import WorkspaceCore

/// A page of the main window, for **Back** and **Forward**. Forms like **New Worktree** are not in it: **Back** closes them.
struct AppPlace: Equatable {
    let selection: String
    /// The view at the top of the window. `nil` on a page without views, like **Home**.
    let view: WorkView?
    let settingsPage: SettingsPage?
    let networkAccessPath: String?
    let folderSizesPath: String?
    let chatID: UUID?
    let showsPrerequisites: Bool
}

/// **Back** and **Forward** in the toolbar.
extension AppModel {
    var place: AppPlace {
        AppPlace(selection: selectedPath ?? Self.homeSelection, view: shownView, settingsPage: settingsPage,
                 networkAccessPath: shownNetworkAccessPath, folderSizesPath: shownFolderSizesPath, chatID: shownChatTask?.id,
                 showsPrerequisites: showsPrerequisites)
    }

    private var showsForm: Bool { newWorktreeRequest != nil || showsCloneProject || editedGroup != nil }

    var canGoBack: Bool { showsSubView || history.canGoBack(where: exists) }
    var canGoForward: Bool { !showsForm && history.canGoForward(where: exists) }

    func goBack() {
        if !showsForm, let place = history.goBack(where: exists) { show(place) } else if showsSubView { closeSubView() }
    }

    func goForward() {
        if !showsForm, let place = history.goForward(where: exists) { show(place) }
    }

    private func show(_ place: AppPlace) {
        // A new selection can start the editor of the folder, so the same folder is not selected again.
        if selectedPath ?? Self.homeSelection != place.selection { selectedPath = place.selection } else { closeSubViews() }
        if let view = place.view { terminals.pickedViews[place.selection] = view }
        settingsPage = place.settingsPage
        networkAccessPath = place.networkAccessPath
        folderSizesPath = place.folderSizesPath
        tasks.chatID = place.chatID
        showsPrerequisites = place.showsPrerequisites
    }

    /// `false` for the page of a folder, a clone or a task that is gone.
    private func exists(_ place: AppPlace) -> Bool {
        if let id = place.chatID, !tasks.list.contains(where: { $0.id == id }) { return false }
        let pages = [Self.homeSelection, Self.settingsSelection, Self.claudeSelection, Self.workspaceTerminalSelection]
        return pages.contains(place.selection) || clones.contains { $0.id == place.selection }
            || snapshot?.target(withPath: place.selection) != nil || snapshot?.project(forSelection: place.selection) != nil
    }
}

/// The arrows at the top left of the page.
struct NavigationButtons: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        HStack(spacing: 2) {
            ToolbarIconButton(title: "Back", systemImage: "chevron.backward") { model.goBack() }
                .keyboardShortcut("[", modifiers: .command)
                .disabled(!model.canGoBack)
                .help(model.canGoBack ? "Go back to the page before (⌘[)" : "There is no page before")
            ToolbarIconButton(title: "Forward", systemImage: "chevron.forward") { model.goForward() }
                .keyboardShortcut("]", modifiers: .command)
                .disabled(!model.canGoForward)
                .help(model.canGoForward ? "Go forward to the next page (⌘])" : "There is no next page")
        }
    }
}
