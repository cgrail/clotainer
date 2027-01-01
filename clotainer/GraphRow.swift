import SwiftUI

/// Half of a line in a row of a git graph: from the top or the bottom edge of the row to its middle.
struct GraphLine {
    /// The lane at the edge.
    let lane: Int
    let edge: VerticalEdge
    /// The lane in the middle. When it is another lane, the line has a round corner.
    let end: Int
    let color: Color
    var dashed = false
}

/// The mark of a row on its lane.
enum GraphNode {
    case person(color: Color)
    case ring(color: Color)
    case merged
    case closed(color: Color)
}

/// A small label after the name, like a branch or a pull request.
struct GraphTag {
    let text: String
    let color: Color
    var help = ""
}

/// One row of a git graph: the time, the lines with the mark, the title, and the person with tags.
/// **Live Map**, **Git history** in **Overview** and **History** in **Git** use it, so they look the same.
struct GraphRow: View {
    static let height: CGFloat = 50, timeWidth: CGFloat = 64, laneWidth: CGFloat = 24, gap: CGFloat = 12
    static func graphWidth(_ laneCount: Int) -> CGFloat { CGFloat(laneCount) * laneWidth + 8 }
    /// Where the title starts.
    static func textLeading(_ laneCount: Int, showsTime: Bool = true) -> CGFloat {
        (showsTime ? timeWidth : 0) + graphWidth(laneCount) + gap
    }

    /// `nil` leaves out the column of the time.
    let time: String?
    let lines: [GraphLine]
    let laneCount: Int
    let node: GraphNode
    let nodeLane: Int
    let title: String
    let name: String
    let avatar: URL?
    var tags: [GraphTag] = []
    /// Draws a line in this color from the mark to a large picture of the person before the title.
    var pointer: Color?
    /// A word and its symbol at the right edge.
    var status: (text: String, icon: String)?

    var body: some View {
        HStack(spacing: 0) {
            if let time {
                Text(time).font(.callout.monospacedDigit()).foregroundStyle(.secondary).lineLimit(1)
                    .frame(width: Self.timeWidth, alignment: .leading)
            }
            graph.frame(width: Self.graphWidth(laneCount), height: Self.height).accessibilityHidden(true)
            HStack(spacing: 10) {
                if pointer != nil { Avatar(name: name, url: avatar, size: 30) }
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).fontWeight(.medium).lineLimit(1)
                    HStack(spacing: 6) {
                        Text(name).foregroundStyle(.secondary).lineLimit(1)
                        ForEach(Array(tags.enumerated()), id: \.offset) { _, tag in
                            Text(tag.text).lineLimit(1).truncationMode(.middle)
                                .foregroundStyle(tag.color)
                                .padding(.horizontal, 6).padding(.vertical, 1)
                                .background(tag.color.opacity(0.12), in: RoundedRectangle(cornerRadius: Metrics.badgeRadius))
                                .help(tag.help)
                        }
                    }
                    .font(.callout)
                }
                Spacer(minLength: 0)
                if let status {
                    Label(status.text, systemImage: status.icon).font(.callout).foregroundStyle(.secondary).fixedSize()
                }
            }
            .padding(.leading, Self.gap).padding(.trailing, 8)
        }
        .contentShape(Rectangle())
    }

    private func x(_ lane: Int) -> CGFloat { CGFloat(lane) * Self.laneWidth + Self.laneWidth / 2 }

    private var graph: some View {
        Canvas { context, size in
            let middle = size.height / 2
            for line in lines {
                let path = Path.lane(from: CGPoint(x: x(line.lane), y: line.edge == .top ? 0 : size.height),
                                     to: CGPoint(x: x(line.end), y: middle))
                context.stroke(path, with: .color(line.color), style: StrokeStyle(lineWidth: 2, dash: line.dashed ? [4, 4] : []))
            }
            if let pointer {
                let path = Path { $0.move(to: CGPoint(x: x(nodeLane), y: middle)); $0.addLine(to: CGPoint(x: size.width + 8, y: middle)) }
                context.stroke(path, with: .color(pointer.opacity(0.5)), lineWidth: 1.5)
            }
        }
        .overlay { mark.position(x: x(nodeLane), y: Self.height / 2) }
    }

    @ViewBuilder private var mark: some View {
        let background = Color(nsColor: .controlBackgroundColor)
        switch node {
        case .person(let color):
            Avatar(name: name, url: avatar, size: 20).padding(2)
                // The line behind the picture must not show through a pale ring.
                .background(color, in: Circle()).background(background, in: Circle())
        case .ring(let color):
            Circle().fill(background).overlay { Circle().strokeBorder(color, lineWidth: 2.5) }.frame(width: 12, height: 12)
        case .merged:
            Image(systemName: "checkmark.circle.fill").font(.system(size: 18)).foregroundStyle(background, Color(nsColor: .labelColor))
        case .closed(let color):
            Image(systemName: "xmark.circle.fill").font(.system(size: 18)).foregroundStyle(background, color)
        }
    }
}

/// The name of the main lane, above the first row.
struct GraphBranchLabel: View {
    let name: String

    var body: some View {
        Label(name, systemImage: "arrow.triangle.branch").font(.caption).lineLimit(1).chip()
            .padding(.leading, GraphRow.timeWidth)
    }
}

private extension Path {
    /// The line of a lane from the edge of a row to a point, with a round corner when the point is on another lane.
    static func lane(from end: CGPoint, to point: CGPoint) -> Path {
        Path { path in
            path.move(to: end)
            if end.x != point.x { path.addArc(tangent1End: CGPoint(x: end.x, y: point.y), tangent2End: point, radius: 8) }
            path.addLine(to: point)
        }
    }
}
