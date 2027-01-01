import XCTest
@testable import WorkspaceCore

final class ProjectTaskChatTests: XCTestCase {
    private var root: URL!
    private var claude: String { root.path + "/claude" }
    private var project: String { claude + "/projects/-work" }

    override func setUpWithError() throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(atPath: project, withIntermediateDirectories: true)
    }

    override func tearDown() { try? FileManager.default.removeItem(at: root) }

    func testTheChatShowsOnlyTheTextsOfTheUserAndOfClaude() throws {
        var task = ProjectTask(projectPath: "/ws/app", text: "Fix it")
        task.worktreePath = root.path
        try FileManager.default.createDirectory(atPath: root.path + "/.clotainer", withIntermediateDirectories: true)
        let file = try ProjectTask.addFollowUp("Why?", worktree: root.path)
        let user = { (text: String) in #"{"type":"user","message":{"content":"\#(text)"}}"# }
        try save([
            user(try XCTUnwrap(ProjectTask.prompt(.first))),
            #"{"type":"assistant","message":{"content":[{"type":"thinking","thinking":"hm"}]}}"#,
            #"{"type":"assistant","message":{"content":[{"type":"text","text":"Done"}]}}"#,
            #"{"type":"user","message":{"content":[{"type":"tool_result","content":"x"}]}}"#,
            #"{"type":"user","isMeta":true,"message":{"content":"meta"}}"#,
            #"{"type":"assistant","isSidechain":true,"message":{"content":"subagent"}}"#,
            #"{"type":"system","content":"x"}"#,
            user("<command-name>/clear</command-name>"),
            user(try XCTUnwrap(ProjectTask.prompt(.followUp(file: file)))),
            #"{"type":"assistant","isApiErrorMessage":true,"message":{"content":[{"type":"text","text":"Limit"}]}}"#,
            user("<b> is wrong"),
            #"{"type":"assist"#
        ], of: task)
        let messages = try XCTUnwrap(task.chat(claudeFolders: ["/gone", claude]))
        XCTAssertEqual(messages.map(\.text), ["Fix it", "Done", "Why?", "Limit", "<b> is wrong"])
        XCTAssertEqual(messages.map(\.role), [.user, .claude, .user, .error, .user])
    }

    func testTheChatDoesNotFollowALinkOfASandbox() throws {
        let task = ProjectTask(projectPath: "/ws/app", text: "Fix it")
        XCTAssertNil(task.chat(claudeFolders: [claude]))
        try save([#"{"type":"user","message":{"content":"secret"}}"#], of: task)
        XCTAssertEqual(task.chat(claudeFolders: [claude])?.count, 1)
        let secret = root.path + "/secret"
        try FileManager.default.moveItem(atPath: path(of: task), toPath: secret)
        try FileManager.default.createSymbolicLink(atPath: path(of: task), withDestinationPath: secret)
        XCTAssertNil(task.chat(claudeFolders: [claude]))
        try FileManager.default.removeItem(atPath: path(of: task))
        XCTAssertEqual(mkfifo(path(of: task), 0o644), 0)
        XCTAssertNil(task.chat(claudeFolders: [claude]), "A pipe does not block the app")
    }

    private func path(of task: ProjectTask) -> String { project + "/" + task.id.uuidString.lowercased() + ".jsonl" }

    private func save(_ lines: [String], of task: ProjectTask) throws {
        try lines.joined(separator: "\n").write(toFile: path(of: task), atomically: true, encoding: .utf8)
    }
}
