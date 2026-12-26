import XCTest
@testable import WorkspaceCore

final class DefaultRuntimeTests: XCTestCase {
    func testTheDefaultSandboxAppliesOnlyToNewProjects() throws {
        let old = Sample.project("old"), new = Sample.project("new"), later = Sample.project("later")
        var settings = AppSettings.defaults
        settings.keepRuntimes(of: [old])
        settings.defaultRuntime = .vm
        settings.keepRuntimes(of: [old, new])
        settings.defaultRuntime = .container
        let loaded = try JSONDecoder().decode(AppSettings.self, from: JSONEncoder().encode(settings))
        XCTAssertEqual([old, new, later].map { loaded.runtime($0.mainCheckout) }, [.macSandbox, .vm, .container])
        XCTAssertEqual(loaded.cloneOptions.runtime, .container)
        var again = loaded
        again.keepRuntimes(of: [new, old])
        XCTAssertEqual(again, loaded, "a scan without a new project changes nothing")
    }

    func testTheProjectsAndGroupsOfOldSettingsStayInTheirContainers() throws {
        let project = Sample.project("app"), onMac = Sample.project("mac")
        var settings = try JSONDecoder().decode(AppSettings.self, from: Data(#"{"projectsWithoutContainer": ["\#(onMac.path)"]}"#.utf8))
        settings.groups = [FolderGroup(name: "both", paths: [project.path])]
        settings.keepRuntimes(of: [project, onMac])
        XCTAssertEqual(settings.runtime(project.mainCheckout), .container)
        XCTAssertEqual(settings.runtime(onMac.mainCheckout), .mac)
        XCTAssertEqual(settings.runtime(settings.groups[0].target(projects: [])), .container)
        XCTAssertEqual(settings.runtime(projectPath: "/new"), .macSandbox)
        XCTAssertEqual(settings.cloneOptions.runtime, .macSandbox)
    }
}
