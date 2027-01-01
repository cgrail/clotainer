import SwiftUI
import WorkspaceCore

/// **Fetch** for the project of `target`.
struct FetchButton: View {
    @Environment(AppModel.self) private var model
    let target: EditorTarget
    /// The parent keeps it, because the button is a new view when the row changes its layout.
    @Binding var isFetching: Bool
    /// Reads the status again after the fetch.
    let reload: () async -> Void

    var body: some View {
        ActionButton(title: "Fetch", systemImage: "arrow.clockwise", isBusy: isFetching, action: fetch)
            .help("Fetch the project, and count the commits of the branch again")
    }

    private func fetch() {
        isFetching = true
        Task {
            do {
                try await model.gitSync.fetch(projectPath: target.projectPath)
            } catch {
                model.errorMessage = error.localizedDescription
            }
            await reload()
            isFetching = false
        }
    }
}

/// **Fetch**, the button of the main branch and **Push** in **Git**, between the title **History**
/// and the last commit. The button of the main branch shows only when the main branch has new commits:
/// **Overview** always shows it, with **Reset**.
struct GitSyncRow: View {
    @Environment(AppModel.self) private var model
    let target: EditorTarget
    /// Reads the history and the changes again after an action.
    let reload: () async -> Void
    @State private var mainStatus: MainStatus?
    @State private var isSyncing = false
    @State private var isFetching = false
    @State private var isPushing = false

    var body: some View {
        // In a narrow column, the buttons show only their icons.
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Metrics.itemGap) { buttons }.labelStyle(.titleAndIcon)
            HStack(spacing: Metrics.itemGap) { buttons }.labelStyle(.iconOnly)
        }
        .controlSize(.small)
        .frame(maxWidth: .infinity, alignment: .leading)
        .task(id: target.path) {
            // The terminal can fetch or change the branch at any time.
            while !Task.isCancelled {
                if !isSyncing { await readStatus() }
                try? await Task.sleep(for: .seconds(5))
            }
        }
    }

    @ViewBuilder private var buttons: some View {
        FetchButton(target: target, isFetching: $isFetching) { await readAll() }
        if let mainStatus, mainStatus.sync.behind > 0 {
            MainSyncButtons(target: target, status: mainStatus, isSyncing: $isSyncing) { await readAll() }
        }
        PushButton(target: target, isPushing: $isPushing)
    }

    private func readStatus() async {
        mainStatus = await model.gitSync.mainStatus(of: target)
    }

    private func readAll() async {
        await readStatus()
        await reload()
    }
}
