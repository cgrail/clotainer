import Foundation
import WorkspaceCore

/// Deletes the containers, their data and the VMs that no folder needs anymore.
extension AppModel {
    /// Deletes the container and the VM of a worktree or a group that the user removed. `start` is its last start.
    func deleteRemovedSandbox(of target: EditorTarget, after start: Task<Void, Never>?) async {
        let deletion = Task {
            // A cancelled start can still make the container or the VM.
            await start?.value
            do {
                try await containers.deleteSandboxes(of: [target])
            } catch {
                errorMessage = error.localizedDescription
            }
        }
        // A new folder with the same path uses the same names, so its start waits.
        stops[target.path] = deletion
        await deletion.value
    }

    /// Deletes the container data of folders that git or another program removed from the workspace folder.
    func deleteGoneContainerData() async {
        guard let rootPath = snapshot?.rootPath else { return }
        // Does not follow a link: a link to a disk that is not connected is still there.
        await containers.deleteGoneData(in: rootPath) { (try? FileManager.default.attributesOfItem(atPath: $0)) != nil }
    }

    /// Deletes the container images that no folder uses, one time after each update of the app.
    func deleteOldImages() async {
        let cleaned = await containers.cleanUpImages(after: settings.imagesCleanedVersion, version: appVersion, used: usedImages)
        if settings.imagesCleanedVersion != cleaned { settings.imagesCleanedVersion = cleaned }
    }
}
