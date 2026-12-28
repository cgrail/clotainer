import AppKit
import SwiftUI
import WorkspaceCore

struct UpdateState {
    /// The new version that is ready to install.
    var readyVersion: String?
    var isChecking = false
    var isInstalling = false
    /// The result of **Check for Updates…**, which a toast shows.
    var notice: UpdateNotice?
}

struct UpdateNotice: Equatable {
    let id = UUID()
    let text: String
}

extension AppModel {
    var appVersion: String { Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "" }

    private var appUpdate: AppUpdate {
        AppUpdate(runner: runner, app: Bundle.main.bundleURL, currentVersion: appVersion)
    }

    /// Looks for a new version at the start and every 6 hours, and downloads it.
    /// shortcut: it stops when a version is ready, so a still newer one comes only after the restart.
    func watchUpdates() {
        Task { [weak self] in
            while let self, self.update.readyVersion == nil {
                // Without a network, the next check tries it again.
                try? await self.prepareUpdate()
                try? await Task.sleep(for: .seconds(6 * 3600))
            }
        }
    }

    /// One check at a time, because all checks download to the same folder.
    private func prepareUpdate() async throws {
        guard !update.isChecking else { return }
        update.isChecking = true
        defer { update.isChecking = false }
        update.readyVersion = try await appUpdate.prepare()
    }

    /// **Check for Updates…**: checks now and always shows the result.
    func checkForUpdates() {
        Task {
            guard await appUpdate.canUpdate() else {
                errorMessage = "This clotainer cannot update itself. It is not a release, or you cannot change its folder. Install the new version by hand."
                return
            }
            do {
                if update.readyVersion == nil { try await prepareUpdate() }
                // A check that started in the meantime shows its result in the menu and with the button.
                guard !update.isChecking else { return }
                update.notice = UpdateNotice(text: update.readyVersion.map { "clotainer \($0) is ready to install." }
                                             ?? "You have the newest version, \(appVersion).")
            } catch {
                errorMessage = "The check for updates failed: \(error.localizedDescription)"
            }
        }
    }

    /// Replaces the app, quits it like ⌘Q and starts the new version.
    func installUpdate() {
        update.isInstalling = true
        Task {
            do {
                try await appUpdate.install()
                try startAgainAfterQuit()
                // Not in this task: `terminate` waits for a task on the main actor, which cannot run before this one ends.
                RunLoop.main.perform { MainActor.assumeIsolated { NSApp.terminate(nil) } }
            } catch {
                update.isInstalling = false
                errorMessage = "The update failed: \(error.localizedDescription)"
            }
        }
    }

    /// A shell waits until this app is gone, because `open` only shows an app that still runs.
    private func startAgainAfterQuit() throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/sh")
        process.arguments = ["-c", #"while kill -0 "$1" 2>/dev/null; do sleep 0.2; done; exec open "$2""#, "sh",
                             String(ProcessInfo.processInfo.processIdentifier), Bundle.main.bundlePath]
        try process.run()
    }
}

/// Shows at the top right of the window when a new version is ready.
struct UpdateButton: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if let version = model.update.readyVersion {
            Button { model.installUpdate() } label: {
                Label(model.update.isInstalling ? "Updating…" : "Update and Restart", systemImage: "arrow.down.circle.fill")
            }
            .labelStyle(.titleAndIcon)
            .disabled(model.update.isInstalling)
            .help("Install clotainer \(version) and start it again. This ends the open terminals and stops the containers.")
        }
    }
}

/// In the app menu, under **About clotainer**.
struct CheckForUpdatesButton: View {
    let model: AppModel

    var body: some View {
        Button(model.update.isChecking ? "Checking for Updates…" : "Check for Updates…") { model.checkForUpdates() }
            .disabled(model.update.isChecking || model.update.isInstalling)
    }
}

/// Shows the result of **Check for Updates…** at the bottom of the window.
struct UpdateToast: View {
    @Environment(\.theme) private var theme
    @Environment(AppModel.self) private var model

    var body: some View {
        ZStack {
            if let notice = model.update.notice {
                Toast(id: notice.id, text: notice.text, systemImage: "checkmark.circle.fill", color: theme.success, seconds: 8) {
                    if model.update.readyVersion != nil {
                        Button("Update and Restart") {
                            model.update.notice = nil
                            model.installUpdate()
                        }
                        .disabled(model.update.isInstalling)
                    }
                } close: { model.update.notice = nil }
                .transition(.opacity)
            }
        }
        .animation(.default, value: model.update.notice)
    }
}
