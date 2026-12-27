import Foundation

/// The pictures of commit authors on GitHub, by the email of the commit.
public struct CommitAvatars: Sendable {
    let runner: CommandRunner

    public init(runner: CommandRunner) {
        self.runner = runner
    }

    /// The picture of an author who hides the email on GitHub. The address then has the account, so this asks nobody.
    /// Each commit can have any email, so only digits or a plain login go into the address of the picture.
    public static func url(email: String) -> URL? {
        if let match = email.wholeMatch(of: #/(\d+)\+[^@]+@users\.noreply\.github\.com/#) {
            return URL(string: "https://avatars.githubusercontent.com/u/\(match.1)?s=64")
        }
        if let match = email.wholeMatch(of: #/([A-Za-z0-9-]+)@users\.noreply\.github\.com/#) {
            return url(login: String(match.1))
        }
        return nil
    }

    /// The picture of a GitHub account. `nil` for a name that is no plain login.
    public static func url(login: String) -> URL? {
        login.wholeMatch(of: #/[A-Za-z0-9-]+/#) == nil ? nil : URL(string: "https://github.com/\(login).png?size=64")
    }

    /// The pictures of the authors in the repository of `remote`, by email in lowercase. Empty when it is not on GitHub or GitHub does not answer.
    // shortcut: only the last 100 commits of the main branch. Read more pages if people miss pictures of older authors.
    public func load(of remote: ProjectRemote) async -> [String: URL] {
        guard remote.host == GitHubProjects.host,
              let result = try? await runner.run(GitHubProjects.tool, ["api", "repos\(remote.url.path)/commits?per_page=100", "--jq", Self.filter]),
              result.succeeded else { return [:] }
        return (try? JSONDecoder().decode([String: URL].self, from: Data(result.output.utf8))) ?? [:]
    }

    static let filter = "[.[] | select(.author.avatar_url and .commit.author.email) "
        + "| {key: (.commit.author.email | ascii_downcase), value: (.author.avatar_url + \"&s=64\")}] | from_entries"
}
