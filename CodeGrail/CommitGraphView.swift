import SwiftUI
import WorkspaceCore

/// The graph at the left of a commit in **History** and in the history card of **Overview**: the lines of the branches, and the picture of the author on its line.
/// It looks like **Live Map** on **Home**.
struct CommitGraphView: View {
    @Environment(\.theme) private var theme
    @Environment(AppModel.self) private var model
    let commit: Commit
    let row: CommitGraph.Row
    /// `true` on the selection color, where the colors of the lines do not show.
    let emphasized: Bool

    private static let laneWidth: CGFloat = 22, nodeY: CGFloat = 20
    // shortcut: more lanes than this share the last one, so that the messages keep their room. Make the graph scroll if people miss a line.
    private static let laneLimit = 6

    /// Lane 0 is at the same place as the dot of **Uncommitted changes**.
    private static func x(_ lane: Int) -> CGFloat { 19 + CGFloat(min(lane, laneLimit - 1)) * laneWidth }
    static func width(laneCount: Int) -> CGFloat { x(laneCount - 1) + 20 }

    var body: some View {
        Canvas { context, size in
            let node = CGPoint(x: Self.x(row.node.lane), y: Self.nodeY)
            func draw(_ line: CommitGraph.Line, _ path: Path) {
                context.stroke(path, with: .color(color(line)), lineWidth: 2)
            }
            for line in row.passing {
                let x = Self.x(line.lane)
                draw(line, .lane(from: CGPoint(x: x, y: 0), to: CGPoint(x: x, y: size.height)))
            }
            for line in row.above { draw(line, .lane(from: CGPoint(x: Self.x(line.lane), y: 0), to: node)) }
            for line in row.below { draw(line, .lane(from: CGPoint(x: Self.x(line.lane), y: size.height), to: node)) }
        }
        .overlay(alignment: .topLeading) {
            Avatar(name: commit.author, url: avatar, size: 20)
                .padding(2)
                .background(color(row.node), in: Circle())
                // The line behind the picture must not show through a pale ring.
                .background(Color(nsColor: .textBackgroundColor), in: Circle())
                .position(x: Self.x(row.node.lane), y: Self.nodeY)
        }
        .accessibilityHidden(true)
    }

    private var avatar: URL? {
        commit.email.flatMap { CommitAvatars.url(email: $0) ?? model.commitAvatars[$0.lowercased()] }
    }

    private func color(_ line: CommitGraph.Line) -> Color {
        if emphasized { return theme.onSelection.opacity(0.7) }
        return line.color == 0 ? .secondary.opacity(0.5) : theme.map[(line.color - 1) % theme.map.count]
    }
}

extension Path {
    /// The line of a lane from the edge of a row to a point, with a round corner when the point is on another lane.
    static func lane(from end: CGPoint, to point: CGPoint) -> Path {
        Path { path in
            path.move(to: end)
            if end.x != point.x { path.addArc(tangent1End: CGPoint(x: end.x, y: point.y), tangent2End: point, radius: 8) }
            path.addLine(to: point)
        }
    }
}
