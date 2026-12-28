import AppKit
import SwiftUI
import WorkspaceCore

extension View {
    /// Copies the full commit ID from the menu.
    func commitMenu(_ commit: Commit) -> some View {
        contextMenu {
            Button("Copy Commit ID") {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(commit.hash, forType: .string)
            }
        }
    }

    /// Reads the last `limit` commits of the branch in `path` and the pictures of their authors while the view shows.
    /// The container can commit at any time, so it reads them again every 5 seconds.
    func readsHistory(of path: String, model: AppModel, limit: Int = GitHistory.pageSize, into commits: Binding<[Commit]>,
                      message: Binding<String?>) -> some View {
        task(id: path) { await model.loadCommitAvatars(path: path) }
        .task(id: [path, String(limit)]) {
            while !Task.isCancelled {
                do {
                    commits.wrappedValue = try await GitHistory(runner: model.runner).commits(in: path, limit: limit)
                    message.wrappedValue = nil
                } catch {
                    message.wrappedValue = error.localizedDescription
                }
                try? await Task.sleep(for: .seconds(5))
            }
        }
    }
}
