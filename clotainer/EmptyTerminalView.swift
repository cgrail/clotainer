import SwiftUI
import WorkspaceCore

/// The terminal view of a folder without an open tab: the shells that it can open, and the commands that ran most.
struct EmptyTerminalView: View {
    @Environment(\.theme) private var theme
    @Environment(AppModel.self) private var model
    let target: EditorTarget

    var body: some View {
        let runtime = model.runtime(target)
        // The shortcuts work only for a folder of a project, not in the terminal of the workspace.
        let hasShortcuts = model.selectedTarget?.path == target.path
        VStack(spacing: Metrics.pagePadding) {
            Image(systemName: "terminal").font(.largeTitle).foregroundStyle(.secondary).accessibilityHidden(true)
            VStack(spacing: 8) {
                Text("No Terminal").font(.title2.weight(.semibold))
                FolderLine(path: target.path)
            }
            HStack(spacing: Metrics.itemGap) {
                if runtime != .mac {
                    button(.sandbox(runtime, macShells: model.terminals.macShells),
                           title: "New \(runtime.title) Terminal", shortcut: hasShortcuts ? "⌘T" : nil)
                        .buttonStyle(.filled)
                }
                if let mac = model.macTerminal {
                    button(mac, title: "New Mac Terminal", shortcut: hasShortcuts ? "⇧⌘T" : nil)
                        .buttonStyle(runtime == .mac ? .filled : .outlined)
                }
            }
            if model.hasCommands(path: target.path) { CommandsCard(target: target).fixedSize(horizontal: false, vertical: true) }
        }
        .frame(maxWidth: 640)
        .padding(Metrics.pagePadding)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(theme.cardPage)
    }

    private func button(_ profile: TerminalProfile, title: String, shortcut: String?) -> some View {
        ActionButton(title: title, systemImage: profile.symbol) { model.terminals.open(profile, for: target) }
            .help(profile.title + (shortcut.map { " (\($0))" } ?? ""))
    }
}
