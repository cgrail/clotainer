import Foundation

/// The filter fields of the sidebar, of **History** and of **New Worktree**. An empty filter finds all. Case and accents do not count.
extension Project {
    /// All targets when the project name matches, else the targets whose folder or branch matches.
    public func targets(matching filter: String) -> [EditorTarget] {
        let all = [mainCheckout] + worktrees
        let filter = filter.trimmingCharacters(in: .whitespaces)
        guard !filter.isEmpty, !name.localizedStandardContains(filter) else { return all }
        return all.filter { $0.name.localizedStandardContains(filter) || ($0.branch?.localizedStandardContains(filter) ?? false) }
    }
}

extension Commit {
    /// The message matches, or the commit ID starts with the filter.
    public func matches(_ filter: String) -> Bool {
        let filter = filter.trimmingCharacters(in: .whitespaces)
        return filter.isEmpty || subject.localizedStandardContains(filter) || hash.hasPrefix(filter.lowercased())
    }
}

extension PullRequest {
    /// The number of a pull request in a filter like `12` or `#12`. `nil` for another text.
    public static func number(in filter: String) -> Int? {
        let filter = filter.trimmingCharacters(in: .whitespaces)
        return Int(filter.hasPrefix("#") ? String(filter.dropFirst()) : filter).flatMap { $0 > 0 ? $0 : nil }
    }

    /// The author filter for the user of the GitHub CLI. GitHub knows who that is.
    public static let me = "@me"

    /// The authors of the pull requests, each one time, by name.
    public static func authors(of pullRequests: [PullRequest]) -> [String] {
        Set(pullRequests.map(\.author.login)).sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }

    /// The `known` pull requests that match the filter and the author, then the other ones that GitHub `found` for them.
    public static func matching(_ filter: String, author: String? = nil, in known: [PullRequest], found: [PullRequest]) -> [PullRequest] {
        let matches = known.filter { $0.matches(filter) && (author == nil || $0.author.login == author) }
        let numbers = Set(matches.map(\.number))
        return matches + found.filter { !numbers.contains($0.number) }
    }

    /// The title, the author or the branch matches, or the number starts with the filter, like `12` or `#12`.
    public func matches(_ filter: String) -> Bool {
        let filter = filter.trimmingCharacters(in: .whitespaces)
        return filter.isEmpty || "#\(number)".hasPrefix(filter) || String(number).hasPrefix(filter)
            || [title, author.login, headRefName].contains { $0.localizedStandardContains(filter) }
    }
}

public enum BranchFilter {
    public static func branches(_ branches: [String], matching filter: String) -> [String] {
        let filter = filter.trimmingCharacters(in: .whitespaces)
        return filter.isEmpty ? branches : branches.filter { $0.localizedStandardContains(filter) }
    }
}

/// The filter field that **Edit > Find** (⌘F) moves the keyboard focus to.
public enum FindTarget: Sendable {
    case sidebar
    case history

    /// **Filter messages** while **Git** shows, unless the sidebar has the keyboard focus. Else the sidebar filter.
    public static func of(sidebarFocused: Bool, shownView: WorkView?) -> FindTarget {
        !sidebarFocused && shownView == .history ? .history : .sidebar
    }
}
