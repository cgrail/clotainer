import Foundation
import WorkspaceCore

/// The pages of the main window that are not a project or a folder: the settings, and the sub views with **Back**.
extension AppModel {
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

    /// The screenshots of a task when they show on the overview of a folder or the page of a project.
    var shownScreenshots: ScreenshotPreview? { shownView == .overview ? tasks.screenshots : nil }

    /// `true` while a sub view shows in place of the content, with **Back** at the top.
    var showsSubView: Bool {
        showsPrerequisites || newWorktreeRequest != nil || showsCloneProject || editedGroup != nil || settingsPage != nil
            || shownNetworkAccessPath != nil || shownFolderSizesPath != nil || shownScreenshots != nil
    }

    /// **Back**: closes the sub view that shows. Its order is the order of the views in `EditorArea`.
    func closeSubView() {
        if showsPrerequisites { showsPrerequisites = false }
        else if newWorktreeRequest != nil { newWorktreeRequest = nil }
        else if showsCloneProject { showsCloneProject = false; pendingClone = nil }
        else if editedGroup != nil { editedGroup = nil }
        else if settingsPage != nil { settingsPage = nil }
        else if shownNetworkAccessPath != nil { networkAccessPath = nil }
        else if shownFolderSizesPath != nil { folderSizesPath = nil }
        else { tasks.screenshots = nil }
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
        folderSizesPath = nil
        tasks.screenshots = nil
    }
}
