import Foundation

/// One commit in the history of a branch.
public struct Commit: Codable, Equatable, Identifiable, Sendable {
    public let hash: String
    public let shortHash: String
    public let author: String
    public let date: Date
    public let subject: String
    /// Branches and tags that point to the commit, for example `origin/main`.
    public let refs: [String]
    /// The lines of the message after the subject. Empty when the message has one line.
    public var body = ""
    /// The email of the author. `nil` in lists that an older version of the app saved, like `parents`.
    public var email: String?
    /// The commits before this one. A merge has two or more, the branch that got the merge first.
    public var parents: [String]?

    public var id: String { hash }
    /// The subject and the other lines, like git shows them.
    public var message: String { body.isEmpty ? subject : subject + "\n\n" + body }
}

/// Reads the history of a worktree with git on the Mac.
public struct GitHistory: Sendable {
    let runner: CommandRunner
    /// Unit separator between the fields of a commit.
    static let separator = "\u{1f}"
    /// Record separator after each commit: the body of a message can have more lines.
    static let terminator = "\u{1e}"

    /// How many commits **Git** shows first, and how many **Load More** adds.
    public static let pageSize = 200

    /// `true` when git can have more commits than the `count` that it gave for `limit`.
    public static func hasMore(count: Int, limit: Int) -> Bool { count >= limit }

    public init(runner: CommandRunner) {
        self.runner = runner
    }

    /// The last `limit` commits of `revision` in `path`, the newest first.
    public func commits(in path: String, limit: Int = pageSize, of revision: String = "HEAD") async throws -> [Commit] {
        let format = ["%H", "%h", "%an", "%at", "%s", "%D", "%ae", "%P", "%b"].joined(separator: Self.separator) + Self.terminator
        let result = try await runner.runChecked("git", HostGit.arguments(in: path, [
            "log", "--max-count=\(limit)", "--format=" + format, revision]))
        return Self.parse(result.output)
    }

    static func parse(_ output: String) -> [Commit] {
        output.components(separatedBy: terminator).compactMap { record in
            let fields = record.trimmingCharacters(in: .newlines).components(separatedBy: separator)
            guard fields.count == 9, let seconds = TimeInterval(fields[3]) else { return nil }
            let refs = fields[5].components(separatedBy: ", ")
                .map { $0.replacingOccurrences(of: "HEAD -> ", with: "").replacingOccurrences(of: "tag: ", with: "") }
                .filter { !$0.isEmpty && $0 != "HEAD" }
            return Commit(hash: fields[0], shortHash: fields[1], author: fields[2],
                          date: Date(timeIntervalSince1970: seconds), subject: fields[4], refs: refs,
                          body: fields[8].trimmingCharacters(in: .whitespacesAndNewlines),
                          email: fields[6], parents: fields[7].split(separator: " ").map(String.init))
        }
    }
}
