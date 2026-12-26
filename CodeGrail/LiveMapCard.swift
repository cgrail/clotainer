import AppKit
import SwiftUI
import WorkspaceCore

/// **Live Map** on **Home**: what happened in the last day in an own or starred repository on GitHub, as a git graph.
/// The pointer on a row shows its details and highlights its pull request. A click opens its page on GitHub.
struct LiveMapCard: View {
    @Environment(\.theme) private var theme
    let repositories: [LiveRepository]
    let now: Date
    /// The repository that the user picked. The first one shows until then, and when the picked one is quiet.
    @AppStorage("liveMapRepository") private var picked = ""
    @State private var hoveredID: String?

    var body: some View {
        let maps = repositories.compactMap { repository in LiveMap(repository, now: now).map { (repository: repository, map: $0) } }
        if let shown = maps.first(where: { $0.repository.name == picked }) ?? maps.first {
            VStack(alignment: .leading, spacing: 12) {
                CardHeader("Live Map", systemImage: "point.topleft.down.to.point.bottomright.curvepath") {
                    HStack(spacing: 12) {
                        people(shown.map.people)
                        Picker("Repository", selection: Binding(get: { shown.repository.name }, set: { picked = $0 })) {
                            ForEach(maps, id: \.repository.name) { Text($0.repository.name).tag($0.repository.name) }
                        }
                        .labelsHidden()
                        .fixedSize()
                        .help("Your repositories and the ones with your star that changed in the last day")
                    }
                }
                rows(shown.map, mainBranch: shown.repository.mainBranch)
            }
            .card()
            // The details of the last rows can cover the next card.
            .zIndex(1)
        }
    }

    private func people(_ people: [LiveRepository.Person]) -> some View {
        HStack(spacing: 8) {
            HStack(spacing: -6) { ForEach(people.prefix(5), id: \.self) { Avatar(name: $0.name, url: $0.avatar, size: 20) } }
            Text(people.count == 1 ? "1 person today" : "\(people.count) people today").foregroundStyle(.secondary)
        }
        .help(people.map(\.name).formatted())
    }

    private func rows(_ map: LiveMap, mainBranch: String) -> some View {
        let highlighted = map.rows.first { $0.id == hoveredID }
        return VStack(alignment: .leading, spacing: 0) {
            GraphBranchLabel(name: mainBranch)
            ForEach(Array(map.rows.enumerated()), id: \.element.id) { index, row in
                LiveMapRow(row: row, laneCount: map.laneCount, isLast: index == map.rows.count - 1,
                           highlighted: highlighted?.pullRequest?.number, color: color(of:))
                    .background(row.id == hoveredID ? AnyShapeStyle(.quaternary.opacity(0.5)) : AnyShapeStyle(.clear),
                                in: RoundedRectangle(cornerRadius: 8))
                    .onHover { isInside in
                        if isInside { hoveredID = row.id } else if hoveredID == row.id { hoveredID = nil }
                    }
                    // Below the row, or above it in the second half of the map.
                    .overlay(alignment: index * 2 < map.rows.count ? .bottomLeading : .topLeading) {
                        if row.id == hoveredID {
                            let isBelow = index * 2 < map.rows.count
                            details(of: row)
                                .padding(.leading, GraphRow.textLeading(map.laneCount))
                                // Without a height, the details start at the edge of the row and do not cover it.
                                .frame(height: 0, alignment: isBelow ? .top : .bottom)
                                .allowsHitTesting(false)
                        }
                    }
                    .zIndex(row.id == hoveredID ? 1 : 0)
            }
        }
    }

    /// The message of a commit or the text of a pull request.
    private func details(of row: LiveMap.Row) -> some View {
        HoverDetails(name: row.person.name, avatar: row.person.avatar, age: Age.text(of: row.date, now: now),
                     text: row.details.isEmpty ? row.title : row.details, files: row.commit?.files,
                     lines: row.commit.map { LineCounts(added: $0.additions, removed: $0.deletions) })
    }

    private func color(of pullRequest: Int?) -> Color {
        pullRequest.map { theme.map[$0 % theme.map.count] } ?? .secondary
    }
}

/// One event of the map: its time, its part of the graph and what happened.
private struct LiveMapRow: View {
    let row: LiveMap.Row
    let laneCount: Int
    let isLast: Bool
    /// The pull request under the pointer. The others are pale.
    let highlighted: Int?
    let color: (Int?) -> Color

    var body: some View {
        let tint = color(row.pullRequest?.number)
        let meetsMain = row.event == .open || row.event == .merged
        Button {
            if let url = row.url, url.scheme == "https" { NSWorkspace.shared.open(url) }
        } label: {
            GraphRow(time: row.date.formatted(date: .omitted, time: .shortened), lines: lines, laneCount: laneCount,
                     node: node(tint), nodeLane: meetsMain ? 0 : row.lane, title: row.title, name: row.person.name, avatar: row.person.avatar,
                     tags: row.pullRequest.map {
                         [GraphTag(text: row.commit == nil ? "#\(String($0.number))" : $0.title, color: tint)]
                     } ?? [],
                     pointer: row.event == .open ? tint : nil, status: status)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(row.title), \(row.person.name), \(status.text)")
        .accessibilityHint("Opens the page on GitHub")
    }

    private var status: (text: String, icon: String) {
        switch row.event {
        case .open: row.pullRequest?.isDraft == true ? ("Draft", "circle.dashed") : ("Open", "arrow.triangle.pull")
        case .started: ("Started", "plus")
        case .pushed: ("Pushed", "arrow.up")
        case .merged: ("Merged", "checkmark")
        case .closed: ("Closed", "xmark")
        }
    }

    private func node(_ tint: Color) -> GraphNode {
        switch row.event {
        case .pushed: .person(color: tint)
        case .open, .started: .ring(color: tint)
        case .merged: .merged
        case .closed: .closed(color: tint)
        }
    }

    /// The main branch, then the lines of the pull requests over it.
    private var lines: [GraphLine] {
        let main = (isLast ? [VerticalEdge.top] : [.top, .bottom]).map { GraphLine(lane: 0, edge: $0, end: 0, color: .primary.opacity(0.6)) }
        return main + row.strands.flatMap { strand in
            let isPale = highlighted != nil && highlighted != strand.pullRequest
            return [(strand.above, VerticalEdge.top), (strand.below, .bottom)].filter { $0.0 != .none }.map { style, edge in
                GraphLine(lane: strand.lane, edge: edge, end: strand.joinsMain ? 0 : strand.lane,
                          color: color(strand.pullRequest).opacity(isPale ? 0.25 : 1), dashed: style == .dashed)
            }
        }
    }
}
