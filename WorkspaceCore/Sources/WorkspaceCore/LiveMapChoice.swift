import Foundation

/// A repository that the user can show in the **Live Map**.
public struct LiveMapChoice: Equatable, Sendable {
    public let repository: LiveRepository
    /// `nil` when nothing happened in the last day.
    public let map: LiveMap?

    /// A repository needs more rows than this in its map of the last day.
    static let quietRows = 10

    /// The busy repositories, and always the picked one: only the user changes the repository of the map.
    /// Empty when no repository is busy and nothing happened in the picked one.
    public static func all(_ repositories: [LiveRepository], picked: String, now: Date = .now) -> [LiveMapChoice] {
        let choices = repositories.map { LiveMapChoice(repository: $0, map: LiveMap($0, now: now)) }
        var shown = choices.filter { $0.map.map { $0.rows.count > quietRows } ?? false || $0.repository.name == picked }
        guard shown.contains(where: { $0.map != nil }) else { return [] }
        if !picked.isEmpty, !shown.contains(where: { $0.repository.name == picked }) {
            shown.append(LiveMapChoice(repository: LiveRepository(name: picked, mainBranch: "main", commits: [], pullRequests: []), map: nil))
        }
        return shown
    }
}

extension [LiveMapChoice] {
    /// The name of the repository `step` places after the one with `name`. After the last one comes the first one.
    public func name(_ step: Int, from name: String) -> String? {
        guard let index = firstIndex(where: { $0.repository.name == name }) else { return first?.repository.name }
        return self[((index + step) % count + count) % count].repository.name
    }
}
