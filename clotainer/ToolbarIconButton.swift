import SwiftUI

/// A flat icon in the toolbar that lights up under the pointer, like **Back**.
/// Its toolbar item hides the glass with `sharedBackgroundVisibility(.hidden)`.
struct ToolbarIconButton: View {
    let title: String
    let systemImage: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage).frame(width: 28, height: 26).hoverFill()
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
    }
}

/// Hides and shows the sidebar with the projects.
struct SidebarToggle: View {
    @Binding var columns: NavigationSplitViewVisibility

    var body: some View {
        let title = columns == .detailOnly ? "Show Sidebar" : "Hide Sidebar"
        ToolbarIconButton(title: title, systemImage: "sidebar.left") {
            withAnimation { columns = columns == .detailOnly ? .all : .detailOnly }
        }
        .help(title)
    }
}
