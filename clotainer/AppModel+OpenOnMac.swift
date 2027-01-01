import AppKit
import SwiftUI
import WorkspaceCore

extension MacApp {
    /// The apps that **Open on Mac** offers for the folder in `path`.
    static func installed(for path: String) -> [MacApp] { available(for: path) { $0.appURL != nil } }

    /// The installed app, or `nil`.
    fileprivate var appURL: URL? {
        bundleIDs.lazy.compactMap { NSWorkspace.shared.urlForApplication(withBundleIdentifier: $0) }.first
    }
}

extension AppModel {
    /// Opens the folder of `target` in `app`, outside the sandbox.
    func open(_ target: EditorTarget, in app: MacApp) {
        Task {
            do {
                guard let appURL = app.appURL else {
                    return errorMessage = "\(app.title) is not installed."
                }
                let url = app == .terminal ? try terminalFile(path: target.path) : app.url(for: target.path)
                _ = try await NSWorkspace.shared.open([url], withApplicationAt: appURL, configuration: NSWorkspace.OpenConfiguration())
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    /// The file that starts the first shell of the Mac in Terminal: fish, or the login shell without fish.
    private func terminalFile(path: String) throws -> URL {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("clotainer-\(UUID().uuidString).command")
        try MacApp.terminalScript(path: path, shell: terminals.macShells.first ?? "/bin/zsh")
            .write(to: file, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: file.path)
        return file
    }
}
