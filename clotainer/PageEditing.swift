import SwiftUI
import WorkspaceCore

/// The button after the title of **Home** and **Overview** that starts and ends the edit of the cards.
struct PageEditButton: View {
    @Binding var isEditing: Bool
    var systemImage = "pencil"

    var body: some View {
        Button(isEditing ? "Done" : "Edit Cards", systemImage: isEditing ? "checkmark" : systemImage) {
            withAnimation { isEditing.toggle() }
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.borderless)
        .foregroundStyle(.secondary)
        .font(.title3)
        .help(isEditing ? "End the edit of the cards" : "Hide, show and move the cards of this page")
    }
}

/// The bar above a card while the user edits the page. A drag of the bar moves the card.
struct PageItemBar: View {
    @Environment(AppModel.self) private var model
    let item: PageItem
    let section: PageSection
    /// The cards on the page, in their order. The arrows skip the other cards of the section.
    let shown: [PageItem]

    var body: some View {
        let index = shown.firstIndex(of: item) ?? 0
        HStack(spacing: 12) {
            Image(systemName: "line.3.horizontal").foregroundStyle(.secondary).accessibilityHidden(true)
            Text(item.title).fontWeight(.medium).lineLimit(1)
            Spacer()
            Button("Move \(item.title) Up", systemImage: "chevron.up") { move(onto: shown[index - 1]) }
                .disabled(index == 0)
                .help("Move the card up")
            Button("Move \(item.title) Down", systemImage: "chevron.down") { move(onto: shown[index + 1]) }
                .disabled(index + 1 >= shown.count)
                .help("Move the card down")
            Button("Hide \(item.title)", systemImage: "minus.circle.fill") {
                withAnimation { model.settings.pageLayout[item] = false }
            }
            .help("Hide the card")
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.borderless)
        .padding(.horizontal, 12).padding(.vertical, 8)
        .contentShape(Rectangle())
        .actionCard()
        .draggable(item.rawValue)
        .pageItemDrop(on: item, in: section, isEditing: true, model: model)
    }

    private func move(onto target: PageItem) {
        withAnimation { model.settings.pageLayout.move(item, onto: target, in: section) }
    }
}

/// The card at the top of a page while the user edits it: the hidden cards, with a button that shows each one again.
struct HiddenPageItems: View {
    @Environment(AppModel.self) private var model
    let section: PageSection
    /// The cards that apply to the page.
    let available: [PageItem]

    var body: some View {
        let hidden = model.settings.pageLayout.items(in: section).filter { available.contains($0) && !model.settings.pageLayout[$0] }
        VStack(alignment: .leading, spacing: 12) {
            CardHeader("Hidden Cards", systemImage: "eye.slash", count: hidden.count) { EmptyView() }
            Text("Drag the bar of a card to move it, or click its arrows. Click − to hide a card and + to show it again.")
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            ForEach(hidden, id: \.self) { item in
                HStack(spacing: 10) {
                    Button("Show \(item.title)", systemImage: "plus.circle.fill") {
                        withAnimation { model.settings.pageLayout[item] = true }
                    }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderless)
                    .help("Show the card")
                    Text(item.title)
                }
            }
        }
        .card()
    }
}

extension View {
    /// A drop of the bar of another card moves that card to the place of `item`.
    func pageItemDrop(on item: PageItem, in section: PageSection, isEditing: Bool, model: AppModel) -> some View {
        dropDestination(for: String.self, isEnabled: isEditing) { names, _ in
            guard let moved = names.first.flatMap(PageItem.init) else { return }
            withAnimation { model.settings.pageLayout.move(moved, onto: item, in: section) }
        }
    }
}
