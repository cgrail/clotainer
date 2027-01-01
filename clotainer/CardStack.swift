import SwiftUI
import WorkspaceCore

extension EnvironmentValues {
    /// The name of the card in `PageLayout`. A card without a name cannot collapse.
    @Entry var cardName: String?
}

/// The content of a card, with the header first. A collapsed card shows only the header.
struct CardStack<Content: View>: View {
    @Environment(AppModel.self) private var model
    @Environment(\.cardName) private var name
    let spacing: CGFloat
    @ViewBuilder let content: Content

    var body: some View {
        let isCollapsed = name.map { model.settings.pageLayout[isCollapsed: $0] } ?? false
        VStack(alignment: .leading, spacing: spacing) {
            Group(subviews: content) { parts in
                if isCollapsed { parts.first } else { parts }
            }
        }
    }
}

/// The icon, the title and the count of a card. A click collapses the card, or shows all of it again.
struct CardTitle: View {
    @Environment(AppModel.self) private var model
    @Environment(\.cardName) private var name
    let title: String
    let systemImage: String
    var count = 0

    var body: some View {
        if let name {
            let isCollapsed = model.settings.pageLayout[isCollapsed: name]
            Button { withAnimation { model.settings.pageLayout[isCollapsed: name].toggle() } } label: {
                HStack(spacing: 8) {
                    label
                    Image(systemName: "chevron.down").imageScale(.small).foregroundStyle(.secondary)
                        .rotationEffect(.degrees(isCollapsed ? -90 : 0))
                }
            }
            .buttonStyle(.cardAction)
            .help(isCollapsed ? "Show the content of the card" : "Show only the title of the card")
            .accessibilityValue(isCollapsed ? "Collapsed" : "Expanded")
        } else {
            label
        }
    }

    private var label: some View {
        HStack(spacing: 8) {
            Image(systemName: systemImage).foregroundStyle(.secondary)
            Text(title).font(.title3.weight(.medium)).lineLimit(1)
            if count > 0 {
                Text("\(count)").font(.callout.weight(.medium).monospacedDigit())
                    .padding(.horizontal, 6).padding(.vertical, 2)
                    .background(.secondary.opacity(0.12), in: RoundedRectangle(cornerRadius: 4, style: .continuous))
            }
        }
    }
}
