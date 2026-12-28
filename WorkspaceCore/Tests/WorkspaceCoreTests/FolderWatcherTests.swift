import XCTest
@testable import WorkspaceCore

final class FolderWatcherTests: XCTestCase {
    func testReportsAChangedFileInASubfolder() throws {
        // The temporary folder is behind a link: the report must still have the path that the watcher got.
        let folder = NSTemporaryDirectory() + UUID().uuidString
        try FileManager.default.createDirectory(atPath: folder + "/sub", withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(atPath: folder) }
        let reported = expectation(description: "report")
        reported.assertForOverFulfill = false
        let watcher = FolderWatcher(path: folder, latency: 0.1) { paths in
            if paths.contains(folder + "/sub/a.txt") { reported.fulfill() }
        }

        try "a".write(toFile: folder + "/sub/a.txt", atomically: false, encoding: .utf8)

        wait(for: [reported], timeout: 10)
        XCTAssertEqual(watcher.path, folder)
    }

    func testFindsTheFoldersOfChangedFiles() {
        let target = { (path: String, kind: EditorTarget.Kind) in
            EditorTarget(path: path, name: "x", branch: "main", kind: kind, projectPath: "/ws/app")
        }
        let app = Project(name: "app", path: "/ws/app", mainCheckout: target("/ws/app", .mainCheckout),
                          worktrees: [target("/ws/worktrees/app-x", .worktree)])
        let snapshot = WorkspaceSnapshot(rootPath: "/ws", projects: [app])

        XCTAssertEqual(snapshot.folders(changedBy: ["/ws/app/a.swift"]), ["/ws/app"])
        XCTAssertEqual(snapshot.folders(changedBy: ["/ws/worktrees/app-x/a.swift"]), ["/ws/worktrees/app-x"])
        XCTAssertEqual(snapshot.folders(changedBy: ["/ws/app-2/a.swift", "/ws/app/.git/objects/ab", "/ws/app/.git/FETCH_HEAD"]), [])
        XCTAssertEqual(snapshot.folders(changedBy: ["/ws/app/.git/worktrees/app-x/index"]), Set(snapshot.folderPaths))
        XCTAssertEqual(snapshot.folders(changedBy: ["/ws/app/.git/logs/HEAD"]), Set(snapshot.folderPaths))
    }
}
