import Foundation

extension ContainerManager {
    /// Deletes the containers with their data, and the VMs, of folders that are gone. Looks for both kinds,
    /// because a folder can have an old VM after a change to a container. The editors must not run.
    public func deleteSandboxes(of targets: [EditorTarget]) async throws {
        await TartVM(runner: runner).delete(names: targets.map(TartVM.name(for:)))
        // Without the tool or its service, there is nothing to delete now. **Disk Space** shows data that stays.
        guard let volumes = try? await runner.runChecked(Self.tool, ["volume", "list", "--format", "json"]).output else { return }
        let existing = targets.filter { volumes.contains("\"\(ContainerSpec.dataVolumeName(for: $0))\"") }
        for target in existing {
            // A crash of the app can leave the container, and then its volume cannot go.
            _ = try? await runner.run(Self.tool, ["delete", "--force", ContainerSpec.containerName(for: target)])
        }
        try await DiskUsage(runner: runner).deleteVolumes(named: existing.map(ContainerSpec.dataVolumeName))
    }

    /// Deletes the stopped containers and the data volumes of folders in `rootPath` that git or another program removed.
    /// Leaves out a volume without the label of its folder (version 0.12 and older) and folders outside `rootPath`:
    /// they can be in another workspace, or on a disk that is not connected. An error keeps the volume for the next time.
    public func deleteGoneData(in rootPath: String, folderExists: (String) -> Bool) async {
        struct Volume: Decodable {
            struct Configuration: Decodable { let name: String; let labels: [String: String]? }
            let configuration: Configuration
        }
        guard let result = try? await runner.run(Self.tool, ["volume", "list", "--format", "json"]), result.succeeded,
              let volumes = try? JSONDecoder().decode([Volume].self, from: Data(result.output.utf8)) else { return }
        for volume in volumes.map(\.configuration) where volume.name.hasPrefix(ContainerSpec.namePrefix) && volume.name.hasSuffix("-data") {
            guard let path = volume.labels?[ContainerSpec.pathLabel], path.hasPrefix(rootPath + "/"), !folderExists(path) else { continue }
            // Without `--force`, a container that runs stays, and then its volume stays too.
            _ = try? await runner.run(Self.tool, ["delete", String(volume.name.dropLast("-data".count))])
            _ = try? await runner.run(Self.tool, ["volume", "delete", volume.name])
        }
    }
}
