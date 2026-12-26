/// The lines of the branches and merges next to the commits of **History**.
/// Lane 0 at the left is the branch itself. Each branch that a merge brought in has a lane next to it.
public struct CommitGraph: Equatable, Sendable {
    public struct Line: Hashable, Sendable {
        public let lane: Int
        /// 0 for the branch itself. Each other line gets the next number.
        public let color: Int
    }

    public struct Row: Equatable, Sendable {
        /// The line that the commit is on.
        public let node: Line
        /// The lines that go past the commit.
        public var passing: [Line] = []
        /// The lines from the top of the row to the commit: from its newer commits.
        public var above: [Line] = []
        /// The lines from the commit to the bottom of the row: to its parents.
        public var below: [Line] = []

        /// One straight line, for a list that does not show all commits.
        public static let plain = Row(node: Line(lane: 0, color: 0), above: [Line(lane: 0, color: 0)], below: [Line(lane: 0, color: 0)])
    }

    /// The row of each commit, by its hash.
    public private(set) var rows: [String: Row] = [:]
    public private(set) var laneCount = 1

    /// `commits` are in the order of the list, the newest first.
    public init(_ commits: [Commit]) {
        /// The commit that each lane goes down to. `nil` is a free lane.
        var lanes: [(hash: String, color: Int)?] = commits.first.map { [($0.hash, 0)] } ?? []
        var colors = 0
        func open(_ hash: String) -> Line {
            colors += 1
            let lane = lanes.firstIndex { $0 == nil } ?? lanes.endIndex
            if lane == lanes.endIndex { lanes.append(nil) }
            lanes[lane] = (hash, colors)
            return Line(lane: lane, color: colors)
        }
        for commit in commits {
            let current = lanes.enumerated().compactMap { index, lane in lane.map { (line: Line(lane: index, color: $0.color), hash: $0.hash) } }
            let above = current.filter { $0.hash == commit.hash }.map(\.line)
            var row = Row(node: above.first ?? open(commit.hash), passing: current.filter { $0.hash != commit.hash }.map(\.line), above: above)
            for line in above { lanes[line.lane] = nil }
            lanes[row.node.lane] = nil
            // With a wrong clock, a parent can be above its child. Its line would never end.
            for (index, parent) in (commit.parents ?? []).enumerated() where rows[parent] == nil {
                if index == 0 {
                    lanes[row.node.lane] = (parent, row.node.color)
                    row.below.append(row.node)
                } else if let lane = lanes.firstIndex(where: { $0?.hash == parent }), let color = lanes[lane]?.color {
                    row.below.append(Line(lane: lane, color: color))
                } else {
                    row.below.append(open(parent))
                }
            }
            rows[commit.hash] = row
            laneCount = max(laneCount, lanes.count)
        }
    }
}
