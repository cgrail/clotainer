import SwiftUI
import WorkspaceCore

/// The cards of an **Overview** in the order of the settings, with one or two cards in a row.
struct OverviewRows<Card: View>: View {
    @Environment(AppModel.self) private var model
    /// The cards that apply to the folder or the group.
    let available: [PageItem]
    /// `true` while the cards have bars to move and hide them.
    let isEditing: Bool
    @ViewBuilder let card: (PageItem) -> Card

    var body: some View {
        if isEditing { HiddenPageItems(section: .overviewCards, available: available).padding(.top, 12) }
        CardOrder(items: model.settings.pageLayout.shownItems(in: .overviewCards).filter(available.contains)) { items in
            CardRows(rows: PageLayout.rows(items)) {
                ForEach(items, id: \.self) { cell($0, shown: items) }
            }
            .padding(.top, 12)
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
        }
        .cardPlace(item)
    }
}

/// Puts one view for each card of `rows` in rows. The cards of a row get the same height, and an empty card takes no space.
/// It is one layout for all rows, so a card that moves to another row stays the same view: its state and its drag go on.
struct CardRows: Layout {
    let rows: [[PageItem]]
    private let spacing: CGFloat = 12

    init(rows: [[PageItem]]) { self.rows = rows }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.replacingUnspecifiedDimensions().width
        return CGSize(width: width, height: frames(width: width, subviews: subviews).map(\.maxY).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (subview, frame) in zip(subviews, frames(width: bounds.width, subviews: subviews)) {
            subview.place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY), proposal: ProposedViewSize(frame.size))
        }
    }

    private func frames(width: CGFloat, subviews: Subviews) -> [CGRect] {
        var frames: [CGRect] = []
        var y: CGFloat = 0
        for row in rows {
            let widths = PageLayout.widths(of: row, in: width, spacing: spacing)
            let height = zip(subviews.dropFirst(frames.count), widths)
                .map { $0.sizeThatFits(ProposedViewSize(width: $1, height: nil)).height }.max() ?? 0
            if height > 0, y > 0 { y += spacing }
            var x: CGFloat = 0
            for width in widths {
                frames.append(CGRect(x: x, y: y, width: width, height: height))
                x += width + spacing
            }
            y += height
        }
        return frames
    }
}
