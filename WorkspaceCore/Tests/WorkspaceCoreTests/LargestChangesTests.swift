import XCTest
@testable import WorkspaceCore

final class LargestChangesTests: XCTestCase {
    private func file(_ path: String, _ status: String = "M") -> ChangedFile {
        ChangedFile(status: status, path: path, oldPath: nil)
    }

    func testSortsAllFilesByTheirChangesWithLockFilesLast() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).path
        try FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(atPath: folder) }
        try "1\n2\n3\n4\n5\n".write(toFile: folder + "/new.txt", atomically: true, encoding: .utf8)
        let runner = FakeRunner()
        runner.on(["git"] + HostGit.arguments(in: folder, ["diff"]), output: [
            "1\t1\tsmall.swift", "900\t10\tweb/package-lock.json", "-\t-\tlogo.png",
            "2\t2\t", "old.swift", "moved.swift", "0\t9\tdeleted.swift", "",
        ].joined(separator: "\0"))
        let files = [file("small.swift"), file("web/package-lock.json"), file("logo.png"),
                     ChangedFile(status: "R", path: "moved.swift", oldPath: "old.swift"), file("deleted.swift", "D"), file("new.txt", "?")]

        let largest = try await WorkingChanges(runner: runner).largestFirst(files, in: folder)

        XCTAssertEqual(largest.map(\.path), ["deleted.swift", "new.txt", "moved.swift", "small.swift", "logo.png", "web/package-lock.json"])
        XCTAssertTrue(runner.calls[0].contains("--no-ext-diff"))
    }

    func testFilesOfTheSameSizeAreInTheOrderOfTheirPaths() async throws {
        let largest = try await WorkingChanges(runner: FakeRunner()).largestFirst([file("b"), file("a")], in: "/ws/p")
        XCTAssertEqual(largest.map(\.path), ["a", "b"])
    }

    func testNamesALockFileAfterTheOtherFiles() async throws {
        let runner = FakeRunner()
        runner.on(["git"], output: "900\t10\tpackage-lock.json\u{0}1\t0\tsmall.swift\u{0}")
        let changes = WorkingChanges(runner: runner)

        let alone = try await changes.largestFirst([file("package-lock.json")], in: "/ws/p")
        let both = try await changes.largestFirst([file("package-lock.json"), file("small.swift")], in: "/ws/p")

        XCTAssertEqual(alone.map(\.path), ["package-lock.json"])
        XCTAssertEqual(both.map(\.path), ["small.swift", "package-lock.json"])
    }

    func testAsksGitForNothingWithoutChanges() async throws {
        let runner = FakeRunner()
        let largest = try await WorkingChanges(runner: runner).largestFirst([], in: "/ws/p")
        XCTAssertEqual(largest, [])
        XCTAssertEqual(runner.calls, [])
    }

    func testTellsHowManyFilesItDoesNotName() {
        XCTAssertEqual(WorkingChanges.othersTitle(count: 53, named: 3), "+50 other files")
        XCTAssertEqual(WorkingChanges.othersTitle(count: 4, named: 3), "+1 other file")
        XCTAssertNil(WorkingChanges.othersTitle(count: 2, named: 2))
        XCTAssertNil(WorkingChanges.othersTitle(count: 0, named: 0))
    }
}
