import Foundation
import WorkspaceCore

/// The pages of the main window that are not a project or a folder: the settings, and the sub views with **Back**.
extension AppModel {
    /// The sidebar selection of the home page. The home page also shows when nothing else is selected.
    nonisolated static let homeSelection = "home"
    nonisolated static let settingsSelection = "settings"

    var showsSettings: Bool { selectedPath == Self.settingsSelection }

    func showSettings() { selectedPath = Self.settingsSelection }

    /// **View > Show Disk Space**: the card is at the bottom of **Home**, so it is hard to find there.
    func showDiskSpace() {
        selectedPath = Self.homeSelection
        closeSubViews()
        scrollsToDiskSpace = true
    }

    /// The project of **Network Access** when it shows on the overview of a folder.
    var shownNetworkAccessPath: String? {
        guard let path = networkAccessPath else { return nil }
        if let target = selectedTarget, target.projectPath == path,
           terminals.shownView(for: target.path, default: defaultView(for: target.path)) == .overview { return path }
        return nil
    }

    /// The folder of **Folder Sizes** when it shows on **Home**, or on the overview of the folder or its project.
    var shownFolderSizesPath: String? {
        shownView == nil || shownView == .overview ? folderSizesPath : nil
    }

    /// The task of **Chat** when it shows on the overview of a project or its main checkout.
    var shownChatTask: ProjectTask? {
        guard shownView == nil || shownView == .overview else { return nil }
        return tasks.list.first { $0.id == tasks.chatID }
    }

    /// `true` while a sub view shows in place of the content, see `goBack`.
    var showsSubView: Bool {
        showsPrerequisites || newWorktreeRequest != nil || showsCloneProject || editedGroup != nil || settingsPage != nil
            || shownNetworkAccessPath != nil || shownChatTask != nil || shownFolderSizesPath != nil
    }

    /// Closes the sub view that shows, like **Back** in a form. Its order is the order of the views in `EditorArea`.
    func closeSubView() {
        if showsPrerequisites { showsPrerequisites = false }
        else if newWorktreeRequest != nil { newWorktreeRequest = nil }
        else if showsCloneProject { showsCloneProject = false; pendingClone = nil }
        else if editedGroup != nil { editedGroup = nil }
        else if settingsPage != nil { settingsPage = nil }
        else if shownNetworkAccessPath != nil { networkAccessPath = nil }
        else if shownChatTask != nil { tasks.chatID = nil }
        else { folderSizesPath = nil }
    }

    /// A new selection in the sidebar closes all sub views.
    func closeSubViews() {
        showsPrerequisites = false
        newWorktreeRequest = nil
        showsCloneProject = false
        pendingClone = nil
        editedGroup = nil
        settingsPage = nil
        networkAccessPath = nil
        tasks.chatID = nil
        folderSizesPath = nil
    }
}
