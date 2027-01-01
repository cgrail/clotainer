import SwiftUI
import WorkspaceCore

/// The views at the top of the window, like "Overview". A row of buttons in place of a segmented control,
/// because a segmented control of macOS shows no color: the counts of **Git** are orange.
struct WorkViewTabs: View {
    @Environment(AppModel.self) private var model
    @Binding var selection: WorkView
    /// The folder whose changed files and commits **Git** counts.
    let path: String
    /// A dot shows that Claude Code in VS Code or a program in the terminal waits for the user.
    var waits: (WorkView) -> Bool = { _ in false }

    var body: some View {
        HStack(spacing: 4) {
            ForEach(model.tabs, id: \.self) { view in
                let isSelected = selection == view
                Button { selection = view } label: {
                    HStack(spacing: 6) {
                        Image(systemName: view.symbol).imageScale(.small).accessibilityHidden(true)
                        Text(view.title)
                        if let counts = view.counts(changedFiles: model.changedFileCounts[path] ?? 0,
                                                    unpushed: model.branchSyncs[path]?.ahead ?? 0) {
                            Text(counts).fontWeight(.semibold).foregroundStyle(.orange)
                        }
                        if waits(view) { Text("●").foregroundStyle(.orange) }
                    }
                    .foregroundStyle(isSelected ? .primary : .secondary)
                    .padding(.horizontal, 10).padding(.vertical, 6)
                    .hoverFill(isSelected: isSelected)
                }
                .buttonStyle(.plain)
                .help(view.shortcutNumber(in: model.tabs).map { "\(view.title) (⌘\($0))" } ?? view.title)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        // The toolbar can give the tabs less width than they need, and then it cuts off a name.
        .fixedSize()
    }
}

private extension WorkView {
    var symbol: String {
        switch self {
        case .overview: "square.grid.2x2"
        case .editor: "chevron.left.forwardslash.chevron.right"
        case .terminal: "terminal"
        case .network: "network"
        case .history: "arrow.triangle.branch"
        case .github: "arrow.triangle.pull"
        case .vm: "macwindow"
        }
    }
}
