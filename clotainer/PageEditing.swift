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
        .buttonStyle(.icon)
        .foregroundStyle(.secondary)
        .help(isEditing ? "End the edit of the cards" : "Hide and show the cards of this page")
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
            Text("Click − in the title row of a card to hide it, and + to show it again. Drag the title row to move a card.")
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            ForEach(hidden, id: \.self) { item in
                HStack(spacing: 10) {
                    Button("Show \(item.title)", systemImage: "plus.circle.fill") {
                        withAnimation { model.settings.pageLayout[item] = true }
                    }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.icon)
                    .foregroundStyle(.secondary)
                    .help("Show the card")
                    Text(item.title)
                }
            }
        }
        .card()
    }
}
