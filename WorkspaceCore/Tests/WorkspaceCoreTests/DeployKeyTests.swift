import XCTest
@testable import WorkspaceCore

final class DeployKeyTests: XCTestCase {
    /// Makes real keys with `ssh-keygen` and answers the other commands from `fake`.
    private struct KeyRunner: CommandRunner {
        let fake: FakeRunner
        func run(_ tool: String, _ arguments: [String]) async throws -> CommandResult {
            guard tool == "ssh-keygen" else { return try await fake.run(tool, arguments) }
            return CommandResult(status: 0, output: try DeployKeyTests.output([tool] + arguments))
        }
    }

    private let folder = FileManager.default.temporaryDirectory.appendingPathComponent("deploy-keys-" + UUID().uuidString).path
    private let fake = FakeRunner()
    private let target = Sample.worktree("app-a", project: "app")
    private var keys: DeployKeys { DeployKeys(runner: KeyRunner(fake: fake), folder: folder) }
    private var files: [String] { (try? FileManager.default.contentsOfDirectory(atPath: folder)) ?? [] }
    private let api = ["gh", "api", "--hostname", "github.com"]

    override func tearDown() { try? FileManager.default.removeItem(atPath: folder) }

    func testMakesAKeyForOneRepositoryAndDeletesIt() async throws {
        fake.on(api + ["repos/me/app/keys"], output: "42\n")
        let key = try await keys.create(for: target, repository: "me/app")
        XCTAssertEqual(key.id, 42)
        let call = try XCTUnwrap(fake.calls.first)
        XCTAssertTrue(call.contains("title=clotainer: app-a"))
        XCTAssertTrue(call.contains("read_only=false"))
        XCTAssertTrue(call.contains { $0.hasPrefix("key=ssh-ed25519 ") })
        XCTAssertFalse(call.contains { $0.contains("PRIVATE KEY") })
        XCTAssertEqual(files, [key.file])
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: folder + "/" + key.file), ["key"], "the public key is not needed anymore")
        XCTAssertEqual(try FileManager.default.attributesOfItem(atPath: folder + "/" + key.file + "/key")[.posixPermissions] as? Int, 0o600)
        XCTAssertTrue(try XCTUnwrap(keys.access(key)).privateKey.contains("PRIVATE KEY"))

        try await keys.delete(key)
        XCTAssertEqual(fake.calls.last, api + ["--method", "DELETE", "repos/me/app/keys/42"])
        XCTAssertNil(keys.access(key))
    }

    @MainActor
    func testOverlappingStartsLeaveOneKey() async throws {
        fake.on(api + ["repos/me/app/keys"], output: "42\n")
        var saved: DeployKey?
        let keys = keys, target = target
        let start = { @MainActor in try await keys.access(for: target, repository: "me/app", saved: { saved }, save: { saved = $0 }) }
        let first = Task { try await start() }, second = Task { try await start() }
        let accesses = [try await first.value, try await second.value]
        XCTAssertEqual(fake.calls.filter { $0.contains("read_only=false") }.count, 2, "both starts made a key")
        XCTAssertEqual(fake.calls.filter { $0.contains("DELETE") }.count, 1)
        let key = try XCTUnwrap(saved)
        XCTAssertEqual(files, [key.file])
        XCTAssertEqual(accesses, [keys.access(key), keys.access(key)])

        // A later start uses the key again. A key without its file gets a new one.
        let count = fake.calls.count
        _ = try await start()
        XCTAssertEqual(fake.calls.count, count)
        try FileManager.default.removeItem(atPath: folder + "/" + key.file)
        _ = try await start()
        XCTAssertNotEqual(saved, key)

        saved = nil
        let cancelled = Task { try await start() }
        cancelled.cancel()
        let result = await cancelled.result
        XCTAssertThrowsError(try result.get()) { XCTAssertTrue($0 is CancellationError) }
        XCTAssertNil(saved)
    }

    func testAKeyThatGitHubRefusesLeavesNoFile() async {
        fake.on(api, status: 1, errorOutput: "gh: Not Found (HTTP 404)")
        do {
            _ = try await keys.create(for: target, repository: "me/app")
            XCTFail("no error")
        } catch { XCTAssertTrue(error.localizedDescription.contains("404")) }
        XCTAssertEqual(files, [])
    }

    func testOnlyAnAdminKnowsThatAKeyIsGone() async throws {
        let key = DeployKey(repository: "me/app", id: 1, projectPath: "/a", file: "f")
        for (admin, isGone) in [("true", true), ("false", false)] {
            let fake = FakeRunner()
            fake.on(api + ["--method", "DELETE"], status: 1, errorOutput: "gh: Not Found (HTTP 404)")
            fake.on(api + ["repos/me/app"], output: admin + "\n")
            do {
                try await DeployKeys(runner: fake, folder: folder).delete(key)
                XCTAssertTrue(isGone)
            } catch { XCTAssertFalse(isGone) }
        }
        let missing = FakeRunner()
        missing.on(["gh"], status: 127)
        do {
            try await DeployKeys(runner: missing, folder: folder).delete(key)
            XCTFail("no error")
        } catch { XCTAssertEqual(error as? GitHubProjectsError, .notInstalled) }
    }

    func testTheRepositoryComesFromOriginOnGitHubOnly() async throws {
        for (origin, name) in [("git@github.com:me/app.git\n", "me/app"), ("https://github.com/me/app\n", "me/app"),
                               ("https://evil.example/github.com/me/app\n", nil), ("", nil)] {
            let fake = FakeRunner()
            fake.on(["git"], output: origin)
            do {
                let found = try await DeployKeys(runner: fake, folder: folder).repository(projectPath: "/a")
                XCTAssertEqual(found, name)
            } catch {
                XCTAssertNil(name)
                XCTAssertEqual(error as? DeployKeyError, .notOnGitHub)
                XCTAssertTrue(error.localizedDescription.contains("github.com"))
            }
        }
    }

    func testAProjectWithDeployKeysNeverGetsTheToken() throws {
        var settings = AppSettings.defaults
        let group = EditorTarget(path: "/g", name: "g", branch: nil, kind: .group, projectPath: "/g",
                                 members: [target, Sample.worktree("b", project: "other")])
        XCTAssertEqual(settings.gitAccess(for: target), .signIn)
        XCTAssertEqual(settings.gitAccess(for: group), .signIn)
        settings.deployKeyRepositories[target.projectPath] = "me/app"
        XCTAssertEqual(settings.gitAccess(for: target), .deployKey(repository: "me/app"))
        XCTAssertEqual(settings.gitAccess(for: group), .none)
        XCTAssertEqual(settings.gitAccess(for: Sample.worktree("b", project: "other")), .signIn)
    }

    func testAKeyIsUnusedWithoutItsFolderOrItsSetting() throws {
        var settings = AppSettings.defaults
        settings.deployKeyRepositories = ["/app": "me/app"]
        settings.deployKeys = ["/app": DeployKey(repository: "me/app", id: 1, projectPath: "/app", file: "a"),
                               "/w/gone": DeployKey(repository: "me/app", id: 2, projectPath: "/app", file: "b"),
                               "/old": DeployKey(repository: "me/old", id: 3, projectPath: "/old", file: "c")]
        settings = try JSONDecoder().decode(AppSettings.self, from: JSONEncoder().encode(settings))
        XCTAssertEqual(Set(settings.unusedDeployKeys { $0 != "/w/gone" }.keys), ["/w/gone", "/old"])
        settings.deployKeyRepositories["/app"] = "me/other"
        XCTAssertEqual(settings.unusedDeployKeys { _ in true }.count, 3, "the user selected another repository")
    }

    func testAContainerGetsTheKeyAndNoToken() throws {
        let spec = ContainerSpec(target: target, settings: .defaults, hostPort: 1, token: "t", gitIdentity: nil,
                                 deployKey: DeployKey.Access(repository: "me/app", folder: "/keys/a", privateKey: "secret\n"))
        XCTAssertEqual(spec.extraAllowedHosts, ["github.com", "ssh.github.com"])
        XCTAssertTrue(spec.runArguments.contains("type=bind,source=/keys/a,target=/data/deploy-key,readonly"))
        XCTAssertTrue(spec.pushEnvironment.contains { $0.contains(" -i /data/deploy-key/key ") })
        for secret in ["secret", Data("secret\n".utf8).base64EncodedString()] {
            XCTAssertFalse(spec.runArguments.contains { $0.contains(secret) }, "each program on the Mac can read the arguments")
        }
        XCTAssertFalse(spec.runArguments.contains { $0.hasPrefix("WW_GIT_TOKEN") })

        // The real git finds the address: SSH for this repository, HTTPS for the others.
        let variables = spec.pushEnvironment.filter { $0.hasPrefix("GIT_CONFIG_") }
        for (address, url) in [("https://github.com/me/app.git", "ssh://git@ssh.github.com:443/me/app.git"),
                               ("git@github.com:me/app.git", "ssh://git@ssh.github.com:443/me/app.git"),
                               ("ssh://git@github.com/me/app", "ssh://git@ssh.github.com:443/me/app"),
                               ("git@github.com:me/other.git", "https://github.com/me/other.git")] {
            XCTAssertEqual(try Self.output(["GIT_CONFIG_GLOBAL=/dev/null", "GIT_CONFIG_SYSTEM=/dev/null"] + variables
                                      + ["git", "ls-remote", "--get-url", address]), url + "\n")
        }
    }

    private static func output(_ words: [String]) throws -> String {
        let process = Process(), pipe = Pipe()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        process.arguments = words
        process.standardOutput = pipe
        try process.run()
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return String(decoding: data, as: UTF8.self)
    }
}
