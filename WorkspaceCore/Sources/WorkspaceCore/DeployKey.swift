import Foundation

/// An SSH key that GitHub accepts for one repository only. Each folder has its own, so the app can delete it with the folder.
/// The coding keys are part of the stored settings: do not rename them.
public struct DeployKey: Codable, Equatable, Sendable {
    /// `owner/name` on github.com.
    public let repository: String
    /// The ID of the key on GitHub.
    public let id: Int
    public let projectPath: String
    /// The name of the folder with the private key, in `DeployKeys.folder`. A container can mount only folders, not files.
    let file: String

    /// What a container or a Mac sandbox gets. The agent in it can read the private key.
    public struct Access: Equatable, Sendable {
        let repository: String
        /// The folder on the Mac with only this key, in the file `keyFile`. A container mounts it.
        let folder: String
        let privateKey: String

        /// The git settings for the key in the file `keyPath`: the addresses of the repository use SSH with the key.
        /// shortcut: git compares only the start of an address, so `owner/name-2` uses the key too. Add a rule for it if a project needs both.
        func gitConfig(keyPath: String) -> [(key: String, value: String)] {
            let host = GitHubProjects.host
            // `-F` and `IdentityAgent`: only this key. `KnownHostsCommand`: only the real GitHub gets a connection.
            let ssh = TerminalCommand.line(["ssh", "-F", "/dev/null", "-i", keyPath, "-o", "IdentitiesOnly=yes", "-o", "IdentityAgent=none",
                                            "-o", "StrictHostKeyChecking=yes", "-o", "UserKnownHostsFile=/dev/null",
                                            "-o", "KnownHostsCommand=/bin/echo [\(DeployKey.sshHost)]:443 \(DeployKey.hostKey)"])
            return [("core.sshCommand", ssh)] + ["https://\(host)/", "git@\(host):", "ssh://git@\(host)/"].map {
                ("url.ssh://git@\(DeployKey.sshHost):443/\(repository).insteadOf", $0 + repository)
            }
        }
    }

    static let keyFile = "key"
    /// SSH of GitHub on the port of HTTPS, which most networks allow.
    static let sshHost = "ssh." + GitHubProjects.host
    /// The public key of GitHub, from https://api.github.com/meta.
    static let hostKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOMqqnkVzrm0SdG6UOoqKLsabgH5C9okWi0dh2l9GKJl"
}

public enum DeployKeyError: Error, Equatable, LocalizedError {
    case notOnGitHub

    public var errorDescription: String? { "The remote origin of this project is not on github.com." }
}

/// Makes and deletes deploy keys with the GitHub CLI on the Mac.
public struct DeployKeys: Sendable {
    let runner: CommandRunner
    let folder: String

    /// - Parameter folder: holds the private keys. Only the user can open it, and no container and no sandbox sees it.
    public init(runner: CommandRunner, folder: String = AppFolders.applicationSupport.appendingPathComponent("deploy-keys").path) {
        self.runner = runner
        self.folder = folder
    }

    /// The GitHub repository of `origin`. A container can write this address, so the user must approve the repository.
    public func repository(projectPath: String) async throws -> String {
        let origin = try await runner.run("git", HostGit.arguments(in: projectPath, ["config", "--get", "remote.origin.url"]))
        guard let repository = RepositoryLink(address: origin.output)?.repository, repository.address == nil else { throw DeployKeyError.notOnGitHub }
        return repository.nameWithOwner
    }

    /// Makes a key and adds it to `repository` with write access.
    public func create(for target: EditorTarget, repository: String) async throws -> DeployKey {
        let file = UUID().uuidString, keyFolder = folder + "/" + file, path = keyFolder + "/" + DeployKey.keyFile
        try FileManager.default.createDirectory(atPath: keyFolder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        defer { try? FileManager.default.removeItem(atPath: path + ".pub") }
        do {
            try await runner.runChecked("ssh-keygen", ["-q", "-t", "ed25519", "-N", "", "-C", "clotainer", "-f", path])
            let publicKey = try String(contentsOfFile: path + ".pub", encoding: .utf8).trimmingCharacters(in: .whitespacesAndNewlines)
            let output = try await gh(["repos/\(repository)/keys", "-f", "title=clotainer: " + target.name, "-f", "key=" + publicKey,
                                       "-F", "read_only=false", "--jq", ".id"])
            guard let id = Int(output) else { throw CocoaError(.fileReadCorruptFile) }
            return DeployKey(repository: repository, id: id, projectPath: target.projectPath, file: file)
        } catch {
            try? FileManager.default.removeItem(atPath: keyFolder)
            throw error
        }
    }

    /// The access for a start of `target`, with the saved key or a new one. A cancelled start makes no key.
    /// Two starts of a folder can overlap, for example when both waited for the image. Then the first saved key stays, so GitHub has no key that the app does not know.
    @MainActor
    public func access(for target: EditorTarget, repository: String, saved: () -> DeployKey?, save: (DeployKey) -> Void) async throws -> DeployKey.Access? {
        try Task.checkCancellation()
        let old = saved()
        if let old {
            if old.repository == repository, let access = access(old) { return access }
            try await delete(old)
        }
        let key = try await create(for: target, repository: repository)
        if let other = saved(), other != old, other.repository == repository, let access = access(other) {
            try await delete(key)
            return access
        }
        save(key)
        return access(key)
    }

    /// `nil` when the file is gone, also after `delete` failed on GitHub.
    public func access(_ key: DeployKey) -> DeployKey.Access? {
        let keyFolder = folder + "/" + key.file
        return (try? String(contentsOfFile: keyFolder + "/" + DeployKey.keyFile, encoding: .utf8)).map {
            DeployKey.Access(repository: key.repository, folder: keyFolder, privateKey: $0)
        }
    }

    /// Deletes the private key on the Mac, then the key on GitHub. A key that is gone on GitHub is no error.
    public func delete(_ key: DeployKey) async throws {
        try? FileManager.default.removeItem(atPath: folder + "/" + key.file)
        do {
            _ = try await gh(["--method", "DELETE", "repos/\(key.repository)/keys/\(key.id)"])
        } catch let error as CommandError where error.result.errorOutput.contains("HTTP 404") {
            // GitHub also says 404 to an account without access. Only an admin of the repository knows that the key is gone.
            guard (try? await gh(["repos/" + key.repository, "--jq", ".permissions.admin"])) == "true" else { throw error }
        }
    }

    private func gh(_ arguments: [String]) async throws -> String {
        let result = try await runner.run(GitHubProjects.tool, ["api", "--hostname", GitHubProjects.host] + arguments)
        if result.status == 127 { throw GitHubProjectsError.notInstalled }
        guard result.succeeded else { throw CommandError(command: "gh api", result: result) }
        return result.output.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

/// How a container or a Mac sandbox signs in to GitHub.
public enum GitAccess: Equatable, Sendable {
    /// With the token of the GitHub CLI sign-in, for all repositories of the user.
    case signIn
    /// With a deploy key for this repository.
    case deployKey(repository: String)
    case none
}

extension AppSettings {
    /// A group with a folder of a project that uses deploy keys gets no access: the token would open all repositories to it.
    public func gitAccess(for target: EditorTarget) -> GitAccess {
        if target.members.contains(where: { deployKeyRepositories[$0.projectPath] != nil }) { return .none }
        return deployKeyRepositories[target.projectPath].map { .deployKey(repository: $0) } ?? .signIn
    }

    /// The keys to delete, by folder: the folder is gone, or its project does not use deploy keys for this repository anymore.
    public func unusedDeployKeys(folderExists: (String) -> Bool) -> [String: DeployKey] {
        deployKeys.filter { path, key in deployKeyRepositories[key.projectPath] != key.repository || !folderExists(path) }
    }
}
