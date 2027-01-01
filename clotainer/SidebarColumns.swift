import SwiftUI

/// The columns of the sidebar. Each row uses them, so the icons are in one line and the names in the next.
enum SidebarColumns {
    /// The symbols have different widths. One width for all aligns them and the names.
    static let icon: CGFloat = 20
    static let spacing: CGFloat = 6
    /// The start of a folder below its project. It puts the symbol, which is narrower than its column, under the name of the project.
    static let indent: CGFloat = 23
    /// The start of the name in a row.
    static func name(indented: Bool) -> CGFloat { (indented ? indent : 0) + icon + spacing }
}

/// The icon of a row in the sidebar.
struct SidebarIcon: View {
    let systemName: String

    var body: some View {
        Image(systemName: systemName).foregroundStyle(.secondary).frame(width: SidebarColumns.icon).accessibilityHidden(true)
    }
}
