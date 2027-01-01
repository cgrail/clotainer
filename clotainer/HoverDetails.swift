import SwiftUI
import WorkspaceCore

/// The details of a commit or a pull request while the pointer is on its row, in each git graph.
struct HoverDetails: View {
    static let width: CGFloat = 340

    @Environment(\.theme) private var theme
    let name: String
    let avatar: URL?
    /// For example "2 hours ago".
    let age: String
    let text: String
    var files: Int?
    /// The lines that the commit added and removed. `nil` for a pull request, and until git gives them.
    var lines: LineCounts?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Avatar(name: name, url: avatar, size: 24)
                Text(name).fontWeight(.medium).lineLimit(1)
                Text(age).foregroundStyle(.secondary).lineLimit(1)
            }
            Text(text).lineLimit(6).fixedSize(horizontal: false, vertical: true)
            if let lines {
                Divider()
                HStack(spacing: 8) {
                    if let files { Text(files == 1 ? "1 file changed" : "\(files) files changed").foregroundStyle(.secondary) }
                    Text("+\(lines.added)").foregroundStyle(theme.added)
                    Text("−\(lines.removed)").foregroundStyle(theme.removed)
                }
                .monospacedDigit()
            }
        }
        .font(.callout)
        .padding(12)
        .frame(width: Self.width, alignment: .leading)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: Metrics.controlRadius, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Metrics.controlRadius, style: .continuous).strokeBorder(.separator))
        .shadow(color: .black.opacity(0.15), radius: 10, y: 3)
    }
}

/// The details of a commit of git. The number of files and lines comes from git when they show.
private struct CommitDetails: View {
    @Environment(AppModel.self) private var model
    let commit: Commit
    let path: String
    @State private var size: (files: Int, lines: LineCounts)?

    var body: some View {
        HoverDetails(name: commit.author, avatar: model.avatar(of: commit), age: Age.text(of: commit.date),
                     text: commit.message, files: size?.files, lines: size?.lines)
            .task { size = try? await GitHistory(runner: model.runner).size(of: commit.hash, in: path) }
    }
}

/// The commit under the pointer and the place of its row.
private struct HoveredCommit: PreferenceKey {
    struct Row {
        let commit: Commit
        let path: String
        let row: Anchor<CGRect>
        let leading: CGFloat
    }

    static var defaultValue: Row? { nil }
    static func reduce(value: inout Row?, nextValue: () -> Row?) { value = value ?? nextValue() }
}

private struct CommitHover: ViewModifier {
    let commit: Commit
    let path: String
    let leading: CGFloat
    @State private var isInside = false
    @State private var shows = false

    func body(content: Content) -> some View {
        content
            .background(isInside ? AnyShapeStyle(.quaternary.opacity(0.5)) : AnyShapeStyle(.clear), in: RoundedRectangle(cornerRadius: Metrics.controlRadius))
            .onHover { isInside = $0 }
            // The pointer often only crosses the rows on its way to another one.
            .task(id: isInside) {
                shows = false
                guard isInside, (try? await Task.sleep(for: .milliseconds(300))) != nil else { return }
                shows = true
            }
            .anchorPreference(key: HoveredCommit.self, value: .bounds) {
                shows && isInside ? HoveredCommit.Row(commit: commit, path: path, row: $0, leading: leading) : nil
            }
    }
}

extension View {
    /// Shows the details of `commit` of the project in `path` while the pointer stays on this row, `leading` points from its left edge.
    /// A parent view with `showsCommitDetails` draws them.
    func commitHover(_ commit: Commit, in path: String, leading: CGFloat) -> some View {
        modifier(CommitHover(commit: commit, path: path, leading: leading))
    }

    /// Draws the details of the commit under the pointer above this whole view, so that no list or card cuts them off.
    func showsCommitDetails() -> some View {
        overlayPreferenceValue(HoveredCommit.self) { hovered in
            GeometryReader { geometry in
                if let hovered {
                    let row = geometry[hovered.row]
                    // Below the row, or above it in the lower half of the view.
                    let isBelow = row.midY < geometry.size.height / 2
                    CommitDetails(commit: hovered.commit, path: hovered.path)
                        .id(hovered.commit.id)
                        // Without a height, the details start at the edge of the row and do not cover it.
                        .frame(height: 0, alignment: isBelow ? .top : .bottom)
                        .offset(x: max(0, min(row.minX + hovered.leading, geometry.size.width - HoverDetails.width - 12)),
                                y: isBelow ? row.maxY : row.minY)
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}
