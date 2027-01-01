import SwiftUI
import WorkspaceCore

struct GitAuthor: View {
    let commit: Commit

    var body: some View {
        let date = Text(commit.date, format: .relative(presentation: .named, unitsStyle: .abbreviated))
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 5) {
                Text(commit.author)
                Text("·")
                date
            }
            date
        }
        .lineLimit(1)
    }
}

/// The folder distinguishes files with the same name.
struct ChangedFileRow: View {
    @Environment(\.theme) private var theme
    @Environment(\.backgroundProminence) private var prominence
    let file: ChangedFile
    var inGit = false

    var body: some View {
        HStack(spacing: 7) {
            if !inGit { Image(systemName: "doc").foregroundStyle(.secondary).imageScale(.small) }
            Group {
                if inGit { oneLine } else { twoLines }
            }
            .lineLimit(1)
            .help(file.oldPath.map { "Renamed from " + $0 } ?? file.path)
            Spacer(minLength: 0)
            if inGit {
                FileStatusIcon(file: file, size: 14).help(file.statusName)
            } else {
                let tint = prominence == .increased ? Color.white : color(file)
                Text(file.statusName)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(tint)
                    .padding(.horizontal, 6).padding(.vertical, 2)
                    .background(tint.opacity(0.12), in: RoundedRectangle(cornerRadius: Metrics.badgeRadius, style: .continuous))
                    .fixedSize()
            }
        }
    }

    private var name: String { (file.path as NSString).lastPathComponent }
    private var folder: String { (file.path as NSString).deletingLastPathComponent }

    private var twoLines: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(name).fontWeight(.medium).truncationMode(.middle)
            Text(folder.isEmpty ? "Project folder" : folder)
                .font(.callout).foregroundStyle(.secondary).truncationMode(.head)
        }
    }

    /// "…Core/Sources/WorkingChanges.swift": the name gets the room first, and the folder shows its end.
    private var oneLine: some View {
        HStack(spacing: 0) {
            if !folder.isEmpty {
                Text(folder).foregroundStyle(.secondary).truncationMode(.head)
                Text("/").foregroundStyle(.secondary).layoutPriority(1)
            }
            Text(name).truncationMode(.middle).layoutPriority(1)
        }
    }

    private func color(_ file: ChangedFile) -> Color {
        switch file.status {
        case "A", "?": theme.added
        case "D", "U": theme.removed
        default: theme.renamed
        }
    }
}

/// What changed in a file, as a colored icon in **Git** and in the sidebar.
struct FileStatusIcon: View {
    @Environment(\.theme) private var theme
    @Environment(\.backgroundProminence) private var prominence
    let file: ChangedFile
    let size: CGFloat

    var body: some View {
        Image(systemName: status.icon)
            .font(.system(size: size, weight: .semibold))
            .foregroundStyle(prominence == .increased ? theme.onSelection : status.tint)
            .accessibilityLabel(file.statusName)
    }

    private var status: (icon: String, tint: Color) {
        switch file.status {
        case "A": ("plus.square", theme.added)
        case "?": ("questionmark.square", theme.added)
        case "D": ("minus.square", theme.removed)
        case "U": ("exclamationmark.square", theme.danger)
        case "C": ("plus.square.on.square", theme.added)
        case "R": ("arrow.right.square", theme.renamed)
        default: ("dot.square", theme.modified)
        }
    }
}
