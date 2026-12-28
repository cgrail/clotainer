import XCTest
@testable import WorkspaceCore

final class AppFoldersTests: XCTestCase {
    func testMovesOldDataOnceAndKeepsNewData() throws {
        let library = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: library) }
        let oldSettings = library.appendingPathComponent("Application Support/WorktreeWorkspace/settings.json")
        try FileManager.default.createDirectory(at: oldSettings.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("old".utf8).write(to: oldSettings)
        let newWebKit = library.appendingPathComponent("WebKit/de.grails.clotainer/data")
        let oldWebKit = library.appendingPathComponent("WebKit/de.grails.WorktreeWorkspace/data")
        for url in [newWebKit, oldWebKit] {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data(url.path.utf8).write(to: url)
        }

        AppFolders.moveOldData(library: library)

        let moved = library.appendingPathComponent("Application Support/clotainer/settings.json")
        XCTAssertEqual(try String(contentsOf: moved, encoding: .utf8), "old")
        XCTAssertFalse(FileManager.default.fileExists(atPath: oldSettings.path))
        // The new web data stays, and the old one is not mixed in.
        XCTAssertEqual(try String(contentsOf: newWebKit, encoding: .utf8), newWebKit.path)
        XCTAssertTrue(FileManager.default.fileExists(atPath: oldWebKit.path))
    }

    func testMakesTheDefaultWorkspaceAndKeepsItsProjects() throws {
        let home = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: home) }

        let path = try AppFolders.makeDefaultWorkspace(home: home)
        XCTAssertTrue(path.hasSuffix(home.lastPathComponent + "/clotainer"))
        try FileManager.default.createDirectory(atPath: path + "/project", withIntermediateDirectories: true)

        XCTAssertEqual(try AppFolders.makeDefaultWorkspace(home: home), path)
        XCTAssertTrue(FileManager.default.fileExists(atPath: path + "/project"))
    }

    func testApplicationSupportHasTheNewName() {
        XCTAssertEqual(AppFolders.applicationSupport.lastPathComponent, "clotainer")
    }
}
