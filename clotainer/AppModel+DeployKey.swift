import Foundation
import WorkspaceCore

/// The deploy keys: access to only the GitHub repository of the project, in place of the token of the GitHub CLI sign-in.
extension AppModel {
    private var deployKeys: DeployKeys { DeployKeys(runner: runner) }

    /// The access for a start of `target`. A folder without a deploy key gets one.
    /// When this fails, the folder starts without access. It never gets the token instead.
    func gitAccess(for target: EditorTarget) async -> (token: String?, deployKey: DeployKey.Access?) {
        switch settings.gitAccess(for: target) {
        case .signIn: return (await gitToken(), nil)
        case .none: return (nil, nil)
        case .deployKey(let repository):
            do {
                if let old = settings.deployKeys[target.path] {
                    if old.repository == repository, let access = deployKeys.access(old) { return (nil, access) }
                    try await deployKeys.delete(old)
                }
                let key = try await deployKeys.create(for: target, repository: repository)
                settings.deployKeys[target.path] = key
                return (nil, deployKeys.access(key))
            } catch {
                errorMessage = "\(target.name) starts without access to GitHub, because the app could not make a deploy key for \(repository). \(error.localizedDescription)"
                return (nil, nil)
            }
        }
    }

    /// The repository for the approval of the user, or `nil` with a message.
    func originRepository(projectPath: String) async -> String? {
        do { return try await deployKeys.repository(projectPath: projectPath) } catch {
            errorMessage = error.localizedDescription
            return nil
        }
    }

    /// Limits the project to `repository`, or gives it the token of the sign-in again with `nil`.
    /// Its running editors start again, also the groups with its folders, because they have the old access.
    func setDeployKeyRepository(_ repository: String?, projectPath: String) {
        settings.deployKeyRepositories[projectPath] = repository
        for path in sessions.keys {
            guard let target = snapshot?.target(withPath: path), [.container, .macSandbox].contains(settings.runtime(target)),
                  ([target] + target.members).contains(where: { $0.projectPath == projectPath }) else { continue }
            restartEditor(for: target)
        }
        Task { await deleteUnusedDeployKeys() }
    }

    /// Deletes the keys of folders that are gone, also when git or another program removed them. After an error, the next refresh tries again.
    func deleteUnusedDeployKeys() async {
        for (path, key) in settings.unusedDeployKeys(folderExists: FileManager.default.fileExists(atPath:)) {
            // The first try deletes the private key, so the message shows only one time.
            let isFirstTry = deployKeys.access(key) != nil
            do {
                try await deployKeys.delete(key)
                if settings.deployKeys[path] == key { settings.deployKeys[path] = nil }
            } catch {
                if isFirstTry { errorMessage = "The app could not delete a deploy key of \(key.repository) on GitHub. It tries again later. \(error.localizedDescription)" }
            }
        }
    }
}
