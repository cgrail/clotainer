import SwiftUI
import WorkspaceCore

/// The largest changed files of a folder under its row in the sidebar. A click opens **Git** with the file.
private struct SidebarChanges: View {
    @Environment(AppModel.self) private var model
    let target: EditorTarget

    var body: some View {
        let count = model.changedFileCounts[target.path] ?? 0
        let files = model.largestChanges[target.path] ?? []
        if count > 0 {
            VStack(alignment: .leading, spacing: 3) {
                ForEach(files) { file in
                    button((file.path as NSString).lastPathComponent, icon: "doc", file: file.id)
                        .help("\(file.path) (\(file.statusName)). Click to show its changes in Git.")
                }
                if let others = WorkingChanges.othersTitle(count: count, named: files.count) {
                    button(others, icon: "ellipsis", file: nil).help("Show all changed files in Git")
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
    }

    private func button(_ title: String, icon: String, file: ChangedFile.ID?) -> some View {
        Button { model.showChanges(of: target, file: file) } label: {
            HStack(spacing: 4) {
                Image(systemName: icon).imageScale(.small).frame(width: 12).accessibilityHidden(true)
                Text(title).lineLimit(1).truncationMode(.middle)
                Spacer(minLength: 0)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

extension View {
    /// Shows the largest changed files of `target` under the row.
    func sidebarChanges(of target: EditorTarget?) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            self
            if let target { SidebarChanges(target: target).padding(.leading, 24) }
        }
    }
}
