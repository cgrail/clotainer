import SwiftUI
import WorkspaceCore

/// The largest changed files of the folder in `path`, in the sidebar and in **Uncommitted changes**.
struct LargestChanges: View {
    @Environment(AppModel.self) private var model
    let path: String
    /// Shows a file in **Git**, or all changed files with `nil`.
    let show: (ChangedFile.ID?) -> Void

    var body: some View {
        let count = model.changedFileCounts[path] ?? 0
        let files = model.largestChanges[path] ?? []
        if count > 0 {
            VStack(alignment: .leading, spacing: 1) {
                ForEach(files) { file in
                    button((file.path as NSString).lastPathComponent, file: file)
                        .help("\(file.path) (\(file.statusName)). Click to show its changes in Git.")
                }
                if let others = WorkingChanges.othersTitle(count: count, named: files.count) {
                    button(others, file: nil).help("Show all changed files in Git")
                }
            }
            .foregroundStyle(.secondary)
        }
    }

    private func button(_ title: String, file: ChangedFile?) -> some View {
        Button { show(file?.id) } label: {
            HStack(spacing: 4) {
                Group {
                    if let file {
                        FileStatusIcon(file: file, size: 10)
                    } else {
                        Image(systemName: "ellipsis").imageScale(.small).accessibilityHidden(true)
                    }
                }
                .frame(width: 12)
                Text(title).lineLimit(1).truncationMode(.middle)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 4).padding(.vertical, 1)
            .hoverFill(cornerRadius: Metrics.badgeRadius)
        }
        .buttonStyle(.plain)
    }
}

/// Shows the largest changed files of `target` under its row in the sidebar.
private struct SidebarChanges: ViewModifier {
    @Environment(AppModel.self) private var model
    let target: EditorTarget?
    let indented: Bool

    func body(content: Content) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            content
            if let target {
                LargestChanges(path: target.path) { model.showChanges(of: target, file: $0) }
                    // The space at the left of a file icon is 5: the icon is then under the name of the folder.
                    .font(.caption).padding(.leading, SidebarColumns.name(indented: indented) - 5)
            }
        }
    }
}

extension View {
    func sidebarChanges(of target: EditorTarget?, indented: Bool = false) -> some View {
        modifier(SidebarChanges(target: target, indented: indented))
    }
}
