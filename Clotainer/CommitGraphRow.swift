import SwiftUI
import WorkspaceCore

/// The commits of a card as a graph, in **Git history** and in the project cards of **Home**. A click on a commit calls `open`.
struct CommitGraphList: View {
    let commits: [Commit]
    /// The folder where git finds the commits.
    let path: String
    var showsOneRef = false
    let open: (Commit.ID) -> Void

    var body: some View {
        let graph = CommitGraph(commits)
        VStack(alignment: .leading, spacing: 0) {
            ForEach(commits) { commit in
                Button { open(commit.id) } label: { CommitGraphRow(commit: commit, graph: graph, showsOneRef: showsOneRef) }
                    .buttonStyle(.plain)
                    .commitHover(commit, in: path, leading: CommitGraphRow.textLeading(graph))
            }
        }
    }
}

/// A commit of git as a row of the graph, in `CommitGraphList` and in **History** of **Git**.
struct CommitGraphRow: View {
    @Environment(\.theme) private var theme
    @Environment(AppModel.self) private var model
    let commit: Commit
    let graph: CommitGraph
    /// `false` in a narrow list.
    var showsTime = true
    /// Shows only the first branch or tag, for a narrow list. Its tooltip has all.
    var showsOneRef = false
    /// `true` on the selection color, where the colors of the lines do not show.
    var emphasized = false

    // shortcut: more lanes than this share the last one, so that the messages keep their room. Make the graph scroll if people miss a line.
    private static let laneLimit = 6
    private static func laneCount(_ graph: CommitGraph) -> Int { min(graph.laneCount, laneLimit) }
    static func textLeading(_ graph: CommitGraph, showsTime: Bool = true) -> CGFloat {
        GraphRow.textLeading(laneCount(graph), showsTime: showsTime)
    }

    var body: some View {
        let row = graph.rows[commit.id] ?? .plain
        let node = lane(row.node)
        let lines = row.passing.flatMap { [line($0, .top, to: lane($0)), line($0, .bottom, to: lane($0))] }
            + row.above.map { line($0, .top, to: node) } + row.below.map { line($0, .bottom, to: node) }
        GraphRow(time: showsTime ? Age.shortText(of: commit.date) : nil, lines: lines, laneCount: Self.laneCount(graph),
                 node: (commit.parents ?? []).count > 1 ? .merged : .person(color: color(row.node)), nodeLane: node,
                 title: commit.subject, name: commit.author, avatar: model.avatar(of: commit), tags: tags(row.node))
            .commitMenu(commit)
    }

    private func tags(_ line: CommitGraph.Line) -> [GraphTag] {
        let tint = emphasized ? theme.onSelection : line.color == 0 ? theme.accent : color(line)
        return commit.refs.prefix(showsOneRef ? 1 : commit.refs.count).map {
            GraphTag(text: $0, color: tint, help: showsOneRef ? commit.refs.joined(separator: ", ") : $0)
        }
    }

    private func lane(_ line: CommitGraph.Line) -> Int { min(line.lane, Self.laneLimit - 1) }

    private func line(_ line: CommitGraph.Line, _ edge: VerticalEdge, to end: Int) -> GraphLine {
        GraphLine(lane: lane(line), edge: edge, end: end, color: color(line))
    }

    private func color(_ line: CommitGraph.Line) -> Color {
        if emphasized { return theme.onSelection.opacity(0.7) }
        return line.color == 0 ? .primary.opacity(0.6) : theme.map[(line.color - 1) % theme.map.count]
    }
}
