import SwiftUI
import WorkspaceCore

/// Where VS Code and the terminal of a folder or a group run, with `SandboxOptions` and `SandboxSettings` below.
/// The switch at the top right sets if the containers and VMs of the project start with a selection. `ContainerCard` has their memory.
struct SandboxCard: View {
    @Environment(AppModel.self) private var model
    /// The project of the firewall switch of its VMs.
    let projectPath: String
    let intro: String
    let selected: FolderRuntime
    /// On the overview of a folder: the runtime of its project, which the card marks.
    var projectRuntime: FolderRuntime?
    /// On the overview of a folder: the folder, for the ports of its container.
    var folderPath: String?
    let select: (FolderRuntime) -> Void

    var body: some View {
        CardStack(spacing: 12) {
            CardHeader("Sandbox", systemImage: "lock.shield") {
                HStack(spacing: 16) {
                    SelectedSandbox(runtime: selected)
                    if !selected.isOnMac { autoStart }
                }
            }
            Text(intro)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            SandboxOptions(projectPath: projectPath, selected: selected, projectRuntime: projectRuntime, select: select)
            if !selected.isOnMac {
                Divider()
                SandboxSettings(projectPath: projectPath, runtime: selected, folderPath: folderPath)
            }
            // A group has no repository.
            if [.container, .macSandbox].contains(selected), model.snapshot?.target(withPath: projectPath)?.kind != .group {
                if selected.isOnMac { Divider() }
                GitHubAccessRow(projectPath: projectPath)
            }
        }
        .card()
    }

    /// If the containers or VMs of the project start when a folder is selected or the app starts.
    private var autoStart: some View {
        let sandbox = selected == .vm ? "VM" : "container"
        return Toggle("Start the \(sandbox) when you select a folder", isOn: Binding(
            get: { model.settings.startsAutomatically(projectPath: projectPath, runtime: selected) },
            set: { model.settings.setStartsAutomatically($0, projectPath: projectPath, runtime: selected) }))
            .help("Also when the app starts. When it is off, start the \(sandbox) with Start. A VM needs more memory and time, so this is off for VMs by default.")
    }
}

/// The name of the selected sandbox in the title row of a collapsed card. Without it, the card shows the options.
struct SelectedSandbox: View {
    @Environment(AppModel.self) private var model
    let runtime: FolderRuntime

    var body: some View {
        if model.settings.pageLayout[isCollapsed: PageItem.sandbox.rawValue] {
            Text(runtime.title).foregroundStyle(.secondary).help("The selected sandbox")
        }
    }
}
