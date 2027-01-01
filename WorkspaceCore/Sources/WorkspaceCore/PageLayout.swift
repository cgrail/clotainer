import Foundation

/// A card, a button or an option of **Home** or **Overview** that the user can hide.
/// The raw values are part of the stored settings: do not rename them.
public enum PageItem: String, CaseIterable, Sendable {
    // Home
    case refresh, liveMap, gitHubProjects, cloneAddress, projects, recentChanges, diskSpace
    // The cards of Overview
    case tasks, history, changedFiles, commands, sandbox, container, network, branches, pullRequests
    // The header of Overview
    case updateAutomatically, fetch, push, mainBranch, folderSizes, openOnMac
    case newBranch, checkOutBranch, checkOutPullRequest

    public var title: String {
        switch self {
        case .refresh: return "Refresh"
        case .liveMap: return "Live Map"
        case .gitHubProjects: return "Projects on GitHub"
        case .cloneAddress: return "Clone a Repository"
        case .projects: return "Projects"
        case .recentChanges: return "Recent Branches and Pull Requests"
        case .diskSpace: return "Disk Space"
        case .tasks: return "Tasks"
        case .history: return "Git History"
        case .changedFiles: return "Changed Files"
        case .commands: return "Commands"
        case .sandbox: return "Sandbox"
        case .container: return "Container or VM"
        case .network: return "Network"
        case .branches: return "Branches"
        case .pullRequests: return "Pull Requests"
        case .updateAutomatically: return "Update Automatically"
        case .fetch: return "Fetch"
        case .push: return "Push"
        case .mainBranch: return "Update, Rebase, Merge or Reset"
        case .folderSizes: return "Folder Sizes"
        case .openOnMac: return "Open on the Mac"
        case .newBranch: return "New Branch"
        case .checkOutBranch: return "Check Out Branch"
        case .checkOutPullRequest: return "Check Out Pull Request"
        }
    }

    /// Two of these cards that follow each other share a row. The other cards use the full width.
    var sharesRow: Bool { self == .history || self == .container || isNarrow }

    /// Next to a card that is not narrow, the card has a fixed width.
    var isNarrow: Bool { self == .changedFiles || self == .network }
}

/// The items of a page that the user can put in a different order.
public enum PageSection: CaseIterable, Sendable {
    case homeCards, overviewCards, overviewButtons, worktreeButtons

    /// The items in the standard order.
    public var items: [PageItem] {
        switch self {
        case .homeCards: return [.gitHubProjects, .cloneAddress, .projects, .liveMap, .recentChanges, .diskSpace]
        case .overviewCards: return [.tasks, .history, .changedFiles, .commands, .sandbox, .container, .network, .branches, .pullRequests]
        case .overviewButtons: return [.fetch, .push, .mainBranch, .folderSizes, .openOnMac]
        case .worktreeButtons: return [.newBranch, .checkOutBranch, .checkOutPullRequest]
        }
    }
}

/// The place of a dragged card between the other cards.
public enum CardDrop: Equatable, Sendable {
    case before(PageItem)
    /// After the last card of the page.
    case after(PageItem)
}

/// Which items **Home** and **Overview** show, and their order. It keeps the names of items from a newer version.
public struct PageLayout: Codable, Equatable, Sendable {
    private var hidden: [String] = []
    private var order: [String] = []
    /// `nil` in the settings of an older version.
    private var collapsed: [String]?

    public init() {}

    /// `true` when the card shows only its title. `card` is the raw value of a `PageItem`, or the name of another card.
    public subscript(isCollapsed card: String) -> Bool {
        get { collapsed?.contains(card) == true }
        set { collapsed = (collapsed ?? []).filter { $0 != card } + (newValue ? [card] : []) }
    }

    /// `true` when the page shows `item`.
    public subscript(item: PageItem) -> Bool {
        get { !hidden.contains(item.rawValue) }
        set {
            hidden.removeAll { $0 == item.rawValue }
            if !newValue { hidden.append(item.rawValue) }
        }
    }

    /// All items of `section` in the order of the user. An item that the saved order does not have comes last.
    public func items(in section: PageSection) -> [PageItem] {
        let saved = order.compactMap(PageItem.init).filter(section.items.contains)
        return saved + section.items.filter { !saved.contains($0) }
    }

    /// The items of `section` that the page shows, in the order of the user.
    public func shownItems(in section: PageSection) -> [PageItem] { items(in: section).filter { self[$0] } }

    /// Moves `item` in front of `next`, or to the end of `section` without `next`. An item of another section stays.
    public mutating func move(_ item: PageItem, before next: PageItem?, in section: PageSection) {
        guard item != next, section.items.contains(item) else { return }
        var items = items(in: section).filter { $0 != item }
        items.insert(item, at: next.flatMap(items.firstIndex) ?? items.endIndex)
        let names = items.map(\.rawValue)
        order = order.filter { !names.contains($0) } + names
    }

    /// Moves `item` to the place of `target`: in front of it on the way up, and behind it on the way down.
    public mutating func move(_ item: PageItem, onto target: PageItem, in section: PageSection) {
        let items = items(in: section)
        guard let from = items.firstIndex(of: item), let to = items.firstIndex(of: target) else { return }
        move(item, before: from < to ? items.dropFirst(to + 1).first : target, in: section)
    }

    /// Moves `item` to the place of a drop.
    public mutating func move(_ item: PageItem, to drop: CardDrop, in section: PageSection) {
        let names = Self.moving(item, to: drop, in: items(in: section)).map(\.rawValue)
        order = order.filter { !names.contains($0) } + names
    }

    /// `items` with `item` at the place of `drop`.
    public static func moving(_ item: PageItem, to drop: CardDrop, in items: [PageItem]) -> [PageItem] {
        var others = items.filter { $0 != item }
        let index = switch drop {
        case .before(let next): others.firstIndex(of: next)
        case .after(let last): others.firstIndex(of: last).map { $0 + 1 }
        }
        guard let index, others.count < items.count else { return items }
        others.insert(item, at: index)
        return others
    }

    /// The place between the other cards of `shown` where the dragged card `item` goes, or `nil` without another card.
    /// The upper half of a row is the place above it, and the lower half the place below it. Next to a card that can share
    /// its row with `item`, the halves are left and right. An empty card has no place.
    /// The place does not depend on the frame of `item`, which moves there during the drag.
    public static func drop(of item: PageItem, at point: CGPoint, among shown: [PageItem], sharesRows: Bool,
                            in frames: [PageItem: CGRect]) -> CardDrop? {
        let others = shown.filter { $0 != item && frames[$0]?.isEmpty == false }
        let rows = sharesRows ? rows(others) : others.map { [$0] }
        let areas = rows.map { row in row.compactMap { frames[$0] }.reduce(CGRect.null) { $0.union($1) } }
        func distance(_ area: CGRect) -> CGFloat { max(area.minY - point.y, 0, point.y - area.maxY) }
        guard let index = areas.indices.min(by: { distance(areas[$0]) < distance(areas[$1]) }) else { return nil }
        let row = rows[index]
        let isBeside = sharesRows && item.sharesRow && row.count == 1 && row[0].sharesRow
        let isAfter = isBeside ? point.x > areas[index].midX : point.y > areas[index].midY
        guard isAfter else { return .before(row[0]) }
        return index + 1 < rows.count ? .before(rows[index + 1][0]) : .after(row[row.count - 1])
    }

    /// -1 or 1 when a drag at `y` is near the top or the bottom of the `visible` part of the page, so the page scrolls. Else 0.
    public static func scrollDirection(at y: CGFloat, in visible: CGRect) -> CGFloat {
        if y < visible.minY + 50 { return -1 }
        return y > visible.maxY - 50 ? 1 : 0
    }

    /// Puts the cards of **Overview** in rows of one or two cards.
    public static func rows(_ items: [PageItem]) -> [[PageItem]] {
        items.reduce(into: []) { rows, item in
            if item.sharesRow, let last = rows.last, last.count == 1, last[0].sharesRow {
                rows[rows.count - 1].append(item)
            } else {
                rows.append([item])
            }
        }
    }

    /// The widths of the cards of `row`. A narrow card next to a wide one has a fixed width.
    public static func widths(of row: [PageItem], in width: CGFloat, spacing: CGFloat) -> [CGFloat] {
        let free = width - spacing * CGFloat(row.count - 1)
        guard row.count == 2, row[0].isNarrow != row[1].isNarrow else { return row.map { _ in max(free / CGFloat(row.count), 0) } }
        let narrow = min(400, free / 2)
        return row.map { max($0.isNarrow ? narrow : free - narrow, 0) }
    }
}
