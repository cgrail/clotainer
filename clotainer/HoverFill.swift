import SwiftUI

/// The fill of an item that the user can click, like a tab: light under the pointer, stronger for the selected item.
private struct HoverFill: ViewModifier {
    let isSelected: Bool
    let cornerRadius: CGFloat
    @State private var isHovered = false

    func body(content: Content) -> some View {
        content
            .background(.primary.opacity(isSelected ? 0.1 : isHovered ? 0.06 : 0),
                        in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .contentShape(Rectangle())
            .onHover { isHovered = $0 }
    }
}

/// A row of the sidebar that lights up under the pointer, in the shape of the selection of the list.
private struct SidebarRow: ViewModifier {
    @Environment(AppModel.self) private var model
    /// The value of `AppModel.selectedPath` that selects the row.
    let selection: String
    @State private var isHovered = false

    func body(content: Content) -> some View {
        let isSelected = model.selectedPath == selection
        content
            .environment(\.isSidebarRowActive, isHovered || isSelected)
            .padding(.vertical, 5)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .onHover { isHovered = $0 }
            // Without insets, the content fills the row, so the highlight has no gaps between two rows.
            .listRowInsets(EdgeInsets())
            .listRowBackground(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(.primary.opacity(isHovered && !isSelected ? 0.06 : 0))
                    .padding(.horizontal, 10))
    }
}

extension EnvironmentValues {
    /// The pointer is on the row of the sidebar, or the row is selected: it shows its buttons.
    @Entry var isSidebarRowActive = false
}

extension View {
    func hoverFill(isSelected: Bool = false, cornerRadius: CGFloat = 6) -> some View {
        modifier(HoverFill(isSelected: isSelected, cornerRadius: cornerRadius))
    }

    func sidebarRow(selection: String) -> some View { modifier(SidebarRow(selection: selection)) }
}
