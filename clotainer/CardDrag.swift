import SwiftUI
import WorkspaceCore

extension EnvironmentValues {
    /// The drag of the page. Without it, the cards of the page have a fixed order.
    @Entry var cardDrag: CardDrag?
    /// `true` while the user edits the page: the title row of each card has a button that hides the card.
    @Entry var isEditingCards = false
}

/// The drag of a card to another place of its page. The card moves there during the drag (`CardOrder`), and a drop saves the order.
@MainActor @Observable
final class CardDrag {
    /// The coordinates of the content of the page, which scroll with it.
    static let space = "cards"

    private(set) var item: PageItem?
    private(set) var location = CGPoint.zero
    /// The place of the card between the other cards.
    private(set) var drop: CardDrop?
    @ObservationIgnored var frames: [PageItem: CGRect] = [:]
    /// The part of the page that the window shows.
    @ObservationIgnored var visible = CGRect.zero
    @ObservationIgnored var pageHeight: CGFloat = 0
    @ObservationIgnored private var shown: [PageItem] = []
    @ObservationIgnored private var sharesRows = false

    /// The direction in which the page scrolls: the pointer is near the top or the bottom of the window.
    var scrollDirection: CGFloat { item == nil ? 0 : PageLayout.scrollDirection(at: location.y, in: visible) }

    /// Moves `item` of the cards `shown` to the pointer.
    func move(_ item: PageItem, to location: CGPoint, among shown: [PageItem], sharesRows: Bool) {
        self.shown = shown
        self.sharesRows = sharesRows
        if self.item != item { withAnimation(.snappy(duration: 0.2)) { self.item = item } }
        update(location)
    }

    /// The page moved below the pointer.
    func scroll(by distance: CGFloat) { update(CGPoint(x: location.x, y: location.y + distance)) }

    func end() {
        item = nil
        drop = nil
    }

    private func update(_ location: CGPoint) {
        self.location = location
        guard let item else { return }
        let new = PageLayout.drop(of: item, at: location, among: shown, sharesRows: sharesRows, in: frames)
        if new != drop { withAnimation(.snappy(duration: 0.2)) { drop = new } }
    }
}

/// The frames of the cards that the page shows now.
private struct CardFrames: PreferenceKey {
    static let defaultValue: [PageItem: CGRect] = [:]

    static func reduce(value: inout [PageItem: CGRect], nextValue: () -> [PageItem: CGRect]) {
        value.merge(nextValue()) { $0.union($1) }
    }
}

extension View {
    /// The title row of a card: a drag moves the card.
    func cardHandle() -> some View { modifier(CardHandle()) }

    /// The card `item`. During its drag, it has a dotted border.
    func cardPlace(_ item: PageItem) -> some View { modifier(CardPlace(item: item)) }

    /// The cards in this content of a scroll view move with a drag.
    func movesCards(in section: PageSection?, scroll: Binding<ScrollPosition>, drag: CardDrag) -> some View {
        modifier(CardDragArea(section: section, scroll: scroll, drag: drag))
    }
}

private struct CardPlace: ViewModifier {
    @Environment(\.theme) private var theme
    @Environment(\.cardDrag) private var drag
    let item: PageItem

    func body(content: Content) -> some View {
        let isDragged = drag?.item == item
        let shape = RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous)
        content
            // Only the top of a tall card moves, so that the other cards stay in the window.
            .frame(maxHeight: isDragged ? 160 : nil, alignment: .top)
            // Without a drag, a card can show parts outside of its frame, like the arrows of **Live Map**.
            .clipShape(shape.inset(by: isDragged ? 0 : -2000))
            .overlay {
                if isDragged {
                    shape.strokeBorder(theme.accent, style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [1, 6])).allowsHitTesting(false)
                }
            }
            .background {
                GeometryReader { proxy in
                    Color.clear.preference(key: CardFrames.self, value: [item: proxy.frame(in: .named(CardDrag.space))])
                }
            }
    }
}

private struct CardHandle: ViewModifier {
    @Environment(AppModel.self) private var model
    @Environment(\.cardDrag) private var drag
    @Environment(\.cardName) private var name
    @Environment(\.cardSection) private var section
    @Environment(\.isEditingCards) private var isEditing

    /// The card, if the page can move it.
    private var item: PageItem? { drag == nil ? nil : name.flatMap(PageItem.init) }

    func body(content: Content) -> some View {
        HStack(spacing: 12) {
            content
            if isEditing, let item {
                Button("Hide \(item.title)", systemImage: "minus.circle.fill") {
                    withAnimation { model.settings.pageLayout[item] = false }
                }
                .labelStyle(.iconOnly)
                .buttonStyle(.icon)
                .foregroundStyle(.secondary)
                .help("Hide the card")
            }
        }
        // The space between the header and the border of the card is a part of the handle.
        .contentShape(Rectangle().inset(by: item == nil ? 0 : -Metrics.cardPadding))
        .highPriorityGesture(
            DragGesture(minimumDistance: 5, coordinateSpace: .named(CardDrag.space))
                .onChanged { value in
                    guard let item, let section else { return }
                    drag?.move(item, to: value.location, among: model.settings.pageLayout.shownItems(in: section),
                               sharesRows: section == .overviewCards)
                }
                .onEnded { _ in
                    guard let drag, let section, let item else { return }
                    withAnimation {
                        if let drop = drag.drop { model.settings.pageLayout.move(item, to: drop, in: section) }
                        drag.end()
                    }
                },
            isEnabled: item != nil)
        .contextMenu { if item != nil { moveButtons } }
        .accessibilityActions { if item != nil { moveButtons } }
        // A card that goes away during its drag gets no end of the drag.
        .onDisappear { if let item, drag?.item == item { drag?.end() } }
    }

    @ViewBuilder
    private var moveButtons: some View {
        Button("Move Up") { move(by: -1) }
        Button("Move Down") { move(by: 1) }
    }

    /// Skips the cards that the page does not show.
    private func move(by offset: Int) {
        guard let drag, let section, let item else { return }
        let cards = model.settings.pageLayout.shownItems(in: section).filter { drag.frames[$0]?.isEmpty == false }
        guard let index = cards.firstIndex(of: item), cards.indices.contains(index + offset) else { return }
        withAnimation { model.settings.pageLayout.move(item, onto: cards[index + offset], in: section) }
    }
}

extension EnvironmentValues {
    /// The cards that the drag of the page moves.
    @Entry fileprivate var cardSection: PageSection?
}

private struct CardDragArea: ViewModifier {
    let section: PageSection?
    @Binding var scroll: ScrollPosition
    let drag: CardDrag

    func body(content: Content) -> some View {
        content
            .environment(\.cardDrag, section == nil ? nil : drag)
            .environment(\.cardSection, section)
            .onPreferenceChange(CardFrames.self) { drag.frames = $0 }
            .overlay(alignment: .topLeading) { CardDragLabel(drag: drag) }
            .coordinateSpace(.named(CardDrag.space))
            .background {
                // Its own view, so that a move of the pointer does not update the page.
                CardDragScroll(drag: drag, scroll: $scroll)
            }
    }
}

/// Scrolls the page while the pointer holds a card near the top or the bottom of the window.
private struct CardDragScroll: View {
    let drag: CardDrag
    @Binding var scroll: ScrollPosition

    var body: some View {
        Color.clear.task(id: drag.scrollDirection) {
            let direction = drag.scrollDirection
            guard direction != 0 else { return }
            while !Task.isCancelled {
                let top = drag.visible.minY
                let next = min(max(top + direction * 10, 0), max(drag.pageHeight - drag.visible.height, 0))
                guard next != top else { return }
                scroll.scrollTo(y: next)
                // The pointer stays in the window, so it moves over the page.
                drag.scroll(by: next - top)
                try? await Task.sleep(for: .milliseconds(16))
            }
        }
    }
}

/// The cards `items` in their order, with the dragged card at its new place.
struct CardOrder<Content: View>: View {
    @Environment(\.cardDrag) private var drag
    let items: [PageItem]
    @ViewBuilder let content: ([PageItem]) -> Content

    var body: some View {
        // Not two branches of `if`: the cards would be new views at the start of a drag.
        content(order)
    }

    private var order: [PageItem] {
        guard let item = drag?.item, let drop = drag?.drop else { return items }
        return PageLayout.moving(item, to: drop, in: items)
    }
}

/// The name of the dragged card at the pointer.
private struct CardDragLabel: View {
    let drag: CardDrag

    var body: some View {
        if let item = drag.item {
            HStack(spacing: 12) {
                Image(systemName: "line.3.horizontal").foregroundStyle(.secondary)
                Text(item.title).font(.headline).lineLimit(1)
            }
            .card(padding: 14)
            .fixedSize()
            .shadow(color: .black.opacity(0.2), radius: 10, y: 4)
            .offset(x: drag.location.x - 20, y: drag.location.y - 22)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}
