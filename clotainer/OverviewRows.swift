import SwiftUI
import WorkspaceCore

/// The cards of an **Overview** in the order of the settings, with one or two cards in a row and a space above each row.
struct OverviewRows<Card: View>: View {
    @Environment(AppModel.self) private var model
    /// The cards that apply to the folder or the group.
    let available: [PageItem]
    /// `true` while the cards have bars to move and hide them.
    let isEditing: Bool
    @ViewBuilder let card: (PageItem) -> Card

    var body: some View {
        let items = model.settings.pageLayout.shownItems(in: .overviewCards).filter(available.contains)
        if isEditing { HiddenPageItems(section: .overviewCards, available: available).padding(.top, 12) }
        ForEach(PageLayout.rows(items), id: \.first) { row in
            if row.count > 1 {
                // A grid row gives its cards the same height.
                Grid(alignment: .top, horizontalSpacing: 12) {
                    GridRow {
                        ForEach(row, id: \.self) { item in
                            cell(item, shown: items).frame(width: PageLayout.hasFixedWidth(item, in: row) ? 400 : nil)
                        }
                    }
                }
                .padding(.top, 12)
            } else if let item = row.first {
                // Without pull requests, their card is empty, so it brings its own space.
                cell(item, shown: items).padding(.top, item == .pullRequests && !isEditing ? 0 : 12)
            }
        }
    }

    private func cell(_ item: PageItem, shown: [PageItem]) -> some View {
        VStack(spacing: 8) {
            if isEditing { PageItemBar(item: item, section: .overviewCards, shown: shown) }
            card(item)
                .environment(\.cardName, item.rawValue)
                // A collapsed card does not fill the height of its row.
                .fixedSize(horizontal: false, vertical: model.settings.pageLayout[isCollapsed: item.rawValue])
                .disabled(isEditing)
                .pageItemDrop(on: item, in: .overviewCards, isEditing: isEditing, model: model)
        }
    }
}
