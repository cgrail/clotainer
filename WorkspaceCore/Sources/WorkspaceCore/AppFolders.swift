import Foundation

/// The folders of the app on the Mac. Up to version 0.3 the app was named Worktree Workspace.
public enum AppFolders {
    public static let name = "Clotainer"
    static let oldName = "WorktreeWorkspace"
    public static let bundleID = "de.grails.Clotainer"
    static let oldBundleID = "de.grails.WorktreeWorkspace"

    /// `~/Library/Application Support/Clotainer`.
    public static var applicationSupport: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent(name)
    }

    /// Makes the workspace folder of a new user, `~/clotainer`, if it is not there, and gives its path.
    public static func makeDefaultWorkspace(home: URL = FileManager.default.homeDirectoryForCurrentUser) throws -> String {
        let folder = home.appendingPathComponent("clotainer")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        // git gives the real path of a project, also when the folder is a link or has the name `Clotainer`.
        return try folder.resourceValues(forKeys: [.canonicalPathKey]).canonicalPath ?? folder.path
    }

    /// Moves the data of the old app name to the new one: the settings, the shared folders and the
    /// storage of the web views with the VS Code settings. Nothing moves when the new folder exists.
    public static func moveOldData(library: URL = FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask)[0],
                                   fileManager: FileManager = .default) {
        let pairs = [("Application Support/" + oldName, "Application Support/" + name),
                     ("WebKit/" + oldBundleID, "WebKit/" + bundleID)]
        for (old, new) in pairs {
            let from = library.appendingPathComponent(old)
            let to = library.appendingPathComponent(new)
            guard fileManager.fileExists(atPath: from.path), !fileManager.fileExists(atPath: to.path) else { continue }
            try? fileManager.createDirectory(at: to.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? fileManager.moveItem(at: from, to: to)
        }
    }
}
