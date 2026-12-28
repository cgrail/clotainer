import XCTest
@testable import WorkspaceCore

final class ContainerImageTests: XCTestCase {
    func testEachLinuxSystemHasItsOwnBaseImageAndName() {
        let images = LinuxSystem.allCases.map { ContainerImage(system: $0) }
        XCTAssertEqual(Set(images.map(\.tag)).count, 4)
        XCTAssertEqual(images.map(\.system.baseImage),
                       ["debian:bookworm-slim", "debian:trixie-slim", "ubuntu:24.04", "ubuntu:26.04"])
        XCTAssertEqual(LinuxSystem.allCases.map(\.title),
                       ["Debian 12", "Debian 13", "Ubuntu 24.04 LTS", "Ubuntu 26.04 LTS"])
        XCTAssertEqual(LinuxSystem.ubuntu2404.id, "ubuntu-24.04")
    }

    func testCleansUpTheImagesOneTimeForEachVersion() async throws {
        let runner = FakeRunner()
        runner.on(["container", "list"], output: "[]")
        runner.on(["container", "image", "list"], output: #"[{"id":"a","configuration":{"name":"clotainer:15"},"variants":[]}]"#)
        let subject = ContainerManager(runner: runner)
        let cleaned = await subject.cleanUpImages(after: "0.13.0", version: "0.14.0", used: [.standard])
        XCTAssertEqual(cleaned, "0.14.0")
        XCTAssertEqual(runner.calls.last, ["container", "image", "delete", "clotainer:15"])

        let calls = runner.calls.count
        let again = await subject.cleanUpImages(after: cleaned, version: "0.14.0", used: [.standard])
        XCTAssertEqual(again, "0.14.0")
        XCTAssertEqual(runner.calls.count, calls)

        runner.on(["container", "image", "delete"], status: 1)
        let failed = await subject.cleanUpImages(after: "0.14.0", version: "0.15.0", used: [.standard])
        XCTAssertEqual(failed, "0.14.0")

        var settings = AppSettings.defaults
        settings.imagesCleanedVersion = cleaned
        XCTAssertEqual(try JSONDecoder().decode(AppSettings.self, from: JSONEncoder().encode(settings)), settings)
    }
}
