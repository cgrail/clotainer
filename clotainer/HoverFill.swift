import SwiftUI

/// The strength of the fills. `.primary` is not fully opaque, so the values are higher than the ones of VS Code.
private enum FillOpacity {
    /// The background of the sidebar is darker, so a weaker fill gives the same gray as the selection of its list.
    static func selected(inSidebar: Bool) -> Double { inSidebar ? 0.11 : 0.17 }
    /// Outside of the sidebar, both values match the lists of VS Code.
    static func hovered(inSidebar: Bool) -> Double { inSidebar ? 0.06 : 0.09 }
}

/// The fill of an item that the user can click, like a tab: light under the pointer, stronger for the selected item.
private struct HoverFill: ViewModifier {
    @Environment(\.isInSidebar) private var inSidebar
    @Environment(\.isEnabled) private var isEnabled
    let isSelected: Bool
    let cornerRadius: CGFloat
    @State private var isHovered = false

    func body(content: Content) -> some View {
        content
            .background(.primary.opacity(isSelected ? FillOpacity.selected(inSidebar: inSidebar)
                                         : isHovered && isEnabled ? FillOpacity.hovered(inSidebar: inSidebar) : 0),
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
            // The list does not report a click on the row that is selected already.
            .simultaneousGesture(TapGesture().onEnded { model.showOverview(of: selection) },
                                 isEnabled: isSelected && model.subViewPath != nil)
            // Without insets, the content fills the row, so the highlight has no gaps between two rows.
            .listRowInsets(EdgeInsets())
            .listRowBackground(
                RoundedRectangle(cornerRadius: Metrics.itemRadius, style: .continuous)
                    // In the background of a list row, the style `.primary` is much weaker than the color.
                    .fill(Color.primary.opacity(isHovered && !isSelected ? FillOpacity.hovered(inSidebar: true) : 0))
                    .padding(.horizontal, 10))
    }
}

extension EnvironmentValues {
    /// The pointer is on the row of the sidebar, or the row is selected: it shows its buttons.
    @Entry var isSidebarRowActive = false
    /// The view is in the sidebar, which has a darker background than the other views.
    @Entry var isInSidebar = false
}

extension View {
    func hoverFill(isSelected: Bool = false, cornerRadius: CGFloat = Metrics.itemRadius) -> some View {
        modifier(HoverFill(isSelected: isSelected, cornerRadius: cornerRadius))
    }

    func sidebarRow(selection: String) -> some View { modifier(SidebarRow(selection: selection)) }
}
