import AppKit
import SwiftUI
import WorkspaceCore

extension View {
    /// A card: a light area with round corners and a thin border. In a grid row, it fills the height of the row.
    func card(padding: CGFloat = Metrics.cardPadding) -> some View {
        self.padding(padding)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous).strokeBorder(.separator))
    }

    /// A small label with a colored fill, for example for a branch name.
    func chip(_ tint: Color = .secondary) -> some View {
        font(.callout.monospaced())
            .padding(.horizontal, 8).padding(.vertical, 3)
            .background(tint.opacity(0.12), in: RoundedRectangle(cornerRadius: Metrics.itemRadius, style: .continuous))
    }
}

/// A page of cards that scrolls. With a `section`, a drag of the header of a card moves the card.
struct CardPage<Content: View>: View {
    @Environment(\.theme) private var theme
    @State private var drag = CardDrag()
    @State private var scroll = ScrollPosition()
    var section: PageSection?
    @ViewBuilder let content: Content

    var body: some View {
        ScrollView {
            VStack(spacing: Metrics.cardGap) { content }
                .padding(Metrics.pagePadding)
                .frame(maxWidth: 1200)
                .frame(maxWidth: .infinity)
                .movesCards(in: section, scroll: $scroll, drag: drag)
        }
        .scrollPosition($scroll)
        .onScrollGeometryChange(for: ScrollGeometry.self, of: \.self) {
            drag.visible = $1.visibleRect
            drag.pageHeight = $1.contentSize.height
        }
        .background(theme.cardPage)
    }
}

/// The title row of a card: an icon, the title, a count if it is not 0, and a control at the right.
struct CardHeader<Trailing: View>: View {
    let title: String
    let systemImage: String
    var count = 0
    @ViewBuilder let trailing: Trailing

    init(_ title: String, systemImage: String, count: Int = 0, @ViewBuilder trailing: () -> Trailing) {
        self.title = title
        self.systemImage = systemImage
        self.count = count
        self.trailing = trailing()
    }

    var body: some View {
        HStack(spacing: 8) {
            CardTitle(title: title, systemImage: systemImage, count: count)
            Spacer()
            trailing
        }
        .cardHandle()
    }
}

/// A button with an arrow at the right of a card title, for example "Show All →".
struct ShowAllButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) { Text("Show All"); Image(systemName: "arrow.right") }
        }
        .buttonStyle(.cardAction)
    }
}

/// A folder path with a button that shows the folder in the Finder.
struct FolderLine: View {
    let path: String

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "folder")
            Text(path).lineLimit(1).truncationMode(.middle).textSelection(.enabled).help(path)
            Button("Show in Finder", systemImage: "arrow.up.forward.square") {
                NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: path)])
            }
            .labelStyle(.iconOnly)
            .buttonStyle(.icon)
            .help("Show the folder in the Finder")
        }
        .foregroundStyle(.secondary)
    }
}

/// A link to the page of the repository in the browser, on any git host.
struct RemoteLine: View {
    let remote: ProjectRemote

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "globe").foregroundStyle(.secondary)
            Link(remote.linkTitle, destination: remote.url)
                .lineLimit(1)
                .buttonStyle(.link)
                .help("Open \(remote.url.absoluteString) in the browser")
        }
    }
}

/// The symbol at the start of a row in a card. All have one width, so the texts of the rows align.
struct RowIcon: View {
    let systemImage: String
    let color: Color

    var body: some View {
        Image(systemName: systemImage)
            .foregroundStyle(color)
            .frame(width: 24, height: 24)
    }
}

/// The last 5 commits of a branch, as the same graph as in **Git** and **Live Map**.
struct HistoryCard: View {
    let path: String
    let branch: String?
    let commits: [Commit]
    let message: String?
    let open: (Commit.ID) -> Void
    /// Opens all commits in another view.
    let showAll: () -> Void

    var body: some View {
        CardStack(spacing: 12) {
            CardHeader("Git history", systemImage: "clock.arrow.circlepath") { ShowAllButton(action: showAll) }
            if let message {
                Text(message).foregroundStyle(.secondary)
            }
            let shown = Array(commits.prefix(OverviewContent.shownCommits))
            if !shown.isEmpty {
                VStack(alignment: .leading, spacing: 0) {
                    GraphBranchLabel(name: branch ?? "detached")
                    CommitGraphList(commits: shown, path: path, open: open)
                }
            }
        }
        .card()
    }
}
