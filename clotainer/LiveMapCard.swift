import AppKit
import SwiftUI
import WorkspaceCore

/// **Live Map** on **Home**: what happened in the last day in an own or starred repository on GitHub, as a git graph.
/// The pointer on a row shows its details and highlights its pull request. A click opens its page on GitHub.
struct LiveMapCard: View {
    @Environment(\.theme) private var theme
    @Environment(AppModel.self) private var model
    let repositories: [LiveRepository]
    let now: Date
    static let pickedKey = "liveMapRepository"
    /// The repository that shows. It is the first one at the start, and then only the user changes it.
    @AppStorage(Self.pickedKey) private var picked = ""
    @State private var hoveredID: String?
    /// What **Load More** asked for, and the last answer to it.
    @State private var wanted: History?
    @State private var loaded: (history: History, repository: LiveRepository)?

    private struct History: Equatable {
        let name: String
        let limit: Int
    }

    /// A new `repository` after a refresh reads the older events again too.
    private struct LoadID: Equatable {
        let history: History?
        let repository: LiveRepository
    }

    var body: some View {
        let choices = LiveMapChoice.all(repositories, picked: picked, now: now)
        if let shown = choices.first(where: { $0.repository.name == picked }) ?? choices.first {
            let name = shown.repository.name
            let older = loaded.flatMap { $0.history.name == name ? $0 : nil }
            let history = wanted.flatMap { $0.name == name ? $0 : nil }
            let map = older.map { LiveMap($0.repository, now: now, limit: $0.history.limit, showsOlder: true) } ?? shown.map
            CardStack(spacing: 12) {
                CardHeader("Live Map", systemImage: "point.topleft.down.to.point.bottomright.curvepath") {
                    HStack(spacing: 12) {
                        people(shown.map?.people ?? [])
                        if model.workspaceRootPath != nil, !model.hasClone(of: name), let link = RepositoryLink(address: name) {
                            // A fork with the same name can have the folder.
                            Button("Clone…") { model.open(link, ownFolder: true) }
                                .controlSize(.small)
                                .help("Show the options of \(name), then clone it into the workspace folder")
                        }
                        Picker("Repository", selection: Binding(get: { name }, set: { picked = $0 })) {
                            ForEach(choices, id: \.repository.name) { Text($0.repository.name).tag($0.repository.name) }
                        }
                        .labelsHidden()
                        .fixedSize()
                        .help("Your repositories and the ones with your star with more than 10 entries in the last day")
                    }
                }
                if let map {
                    rows(map, mainBranch: shown.repository.mainBranch)
                } else {
                    Text(older == nil ? "No events in the last 24 hours." : "No events.").foregroundStyle(.secondary)
                }
                if let next = map?.nextLimit ?? (older == nil ? LiveMap.firstLimit : nil) {
                    let isLoading = history != nil && history != older?.history
                    Button(isLoading ? "Loading…" : "Load More") { wanted = History(name: name, limit: next) }
                        .buttonStyle(.cardAction)
                        .disabled(isLoading)
                        .help("Show older commits and pull requests")
                        .frame(maxWidth: .infinity)
                }
            }
            .card()
            .overlay { if choices.count > 1, !model.settings.pageLayout[isCollapsed: PageItem.liveMap.rawValue] { arrows(choices, from: name) } }
            .onAppear { picked = name }
            .task(id: LoadID(history: history, repository: shown.repository)) {
                if let history { await loadOlder(history) }
            }
            // The details of the last rows can cover the next card.
            .zIndex(1)
        }
    }

    private func loadOlder(_ history: History) async {
        let repository = await LiveRepositories(runner: model.runner).older(history.name, limit: history.limit)
        guard !Task.isCancelled else { return }
        if let repository {
            loaded = (history, repository)
        } else if loaded?.history != history {
            // The events that show stay, and the button works again.
            wanted = loaded.flatMap { $0.history.name == history.name ? $0.history : nil }
            model.errorMessage = "GitHub did not send the older events of \(history.name). Try again."
        }
    }

    /// The arrows in the margins of the page, in the middle of the part of the card that the window shows.
    private func arrows(_ choices: [LiveMapChoice], from name: String) -> some View {
        GeometryReader { proxy in
            let card = CGRect(origin: .zero, size: proxy.size)
            let visible = card.intersection(proxy.bounds(of: .scrollView) ?? card)
            let y = visible.isEmpty ? card.midY : visible.midY
            arrow("Previous Repository", systemImage: "chevron.left", to: choices.name(-1, from: name)).position(x: -12, y: y)
            arrow("Next Repository", systemImage: "chevron.right", to: choices.name(1, from: name)).position(x: card.maxX + 12, y: y)
        }
    }

    private func arrow(_ title: String, systemImage: String, to name: String?) -> some View {
        Button { if let name { picked = name } } label: {
            Label(title, systemImage: systemImage)
                .labelStyle(.iconOnly)
                .font(.title2.weight(.semibold))
                .foregroundStyle(.secondary)
                // The margin of the page is 24 points wide.
                .frame(width: 24, height: 60)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(title + (name.map { ": " + $0 } ?? ""))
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
                LiveMapRow(row: row, now: now, laneCount: map.laneCount, isLast: index == map.rows.count - 1,
                           highlighted: highlighted?.pullRequest?.number, color: color(of:))
                    .background(row.id == hoveredID ? AnyShapeStyle(.quaternary.opacity(0.5)) : AnyShapeStyle(.clear),
                                in: RoundedRectangle(cornerRadius: Metrics.controlRadius))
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
    let now: Date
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
            GraphRow(time: time, lines: lines, laneCount: laneCount,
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

    /// The time in the last day, else the day.
    private var time: String {
        now.timeIntervalSince(row.date) < LiveRepositories.period
            ? row.date.formatted(date: .omitted, time: .shortened) : Age.shortText(of: row.date, now: now)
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
