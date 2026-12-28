import SwiftUI
import WorkspaceCore

/// What the containers and Mac sandboxes of a project can reach on GitHub: all repositories of the user, or only the one of the project.
struct GitHubAccessRow: View {
    @Environment(AppModel.self) private var model
    let projectPath: String
    /// The repository that waits for the approval of the user.
    @State private var pendingRepository: String?

    var body: some View {
        let repository = model.settings.deployKeyRepositories[projectPath]
        SettingRow("GitHub", systemImage: "key") {
            Toggle("Only the repository of this project", isOn: Binding(get: { repository != nil }, set: { set($0) }))
                .toggleStyle(.switch)
                .labelsHidden()
            Text(repository.map { "Only \($0)" } ?? "All repositories of your GitHub CLI sign-in")
        }
        .help("On: each folder of the project gets its own deploy key, which can only fetch and push this repository. The app deletes the key when you remove the folder. A change starts the running folders of the project again.")
        .confirmationDialog("Use deploy keys for \(pendingRepository ?? "")?",
                            isPresented: Binding(get: { pendingRepository != nil }, set: { if !$0 { pendingRepository = nil } })) {
            Button("Use Deploy Keys") { model.setDeployKeyRepository(pendingRepository, projectPath: projectPath) }
        } message: {
            Text("When a folder of the project starts in a container or a Mac sandbox, the app adds a deploy key with write access to this repository on GitHub. You must be an admin of the repository. The folders do not get the token of your GitHub CLI sign-in anymore. Running folders start again.")
        }
    }

    private func set(_ isOn: Bool) {
        guard isOn else { return model.setDeployKeyRepository(nil, projectPath: projectPath) }
        Task { pendingRepository = await model.originRepository(projectPath: projectPath) }
    }
}
