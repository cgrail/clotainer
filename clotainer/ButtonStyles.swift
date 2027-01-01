import SwiftUI

/// The text buttons of the app: a thin border (`outlined`), the accent color for the main action of a page (`filled`),
/// or only a fill under the pointer (`quiet`). `ContentView` sets `outlined` for all pages, so a button needs a style
/// only when it looks different. A destructive button is red.
struct BoxButtonStyle: ButtonStyle {
    enum Kind { case outlined, filled, quiet }

    @Environment(\.theme) private var theme
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.controlSize) private var controlSize
    let kind: Kind

    func makeBody(configuration: Configuration) -> some View {
        let isSmall = controlSize == .small || controlSize == .mini
        let shape = RoundedRectangle(cornerRadius: isSmall ? Metrics.itemRadius : Metrics.controlRadius, style: .continuous)
        let label = configuration.label
            .fontWeight(.medium)
            .lineLimit(1)
            .padding(.horizontal, isSmall ? 8 : 10)
            .frame(minHeight: isSmall ? Metrics.smallControlHeight : Metrics.controlHeight)
        Group {
            switch kind {
            case .filled:
                label.foregroundStyle(theme.onAccent)
                    .hoverFill(cornerRadius: shape.cornerSize.width)
                    .background(configuration.role == .destructive ? theme.danger : theme.accent, in: shape)
            case .outlined:
                label.foregroundStyle(configuration.role == .destructive ? theme.danger : Color.primary)
                    .hoverFill(cornerRadius: shape.cornerSize.width)
                    .overlay(shape.strokeBorder(.separator))
            case .quiet:
                label.foregroundStyle(configuration.role == .destructive ? theme.danger : Color.primary)
                    .hoverFill(cornerRadius: shape.cornerSize.width)
            }
        }
        .contentShape(.focusEffect, shape)
        .opacity(configuration.isPressed || !isEnabled ? 0.5 : 1)
    }
}

/// A button in a card that stays in the app: plain text that lights up under the pointer. A link that opens the browser is blue.
/// Also for a button with only an icon (`icon`), like a trash button. The caller sets the color.
struct CardActionStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    var isIcon = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .frame(minWidth: isIcon ? 16 : nil, minHeight: isIcon ? 16 : nil)
            .opacity(configuration.isPressed || !isEnabled ? 0.5 : 1)
            .padding(.horizontal, isIcon ? 4 : 6).padding(.vertical, 4)
            .hoverFill()
            .contentShape(.focusEffect, RoundedRectangle(cornerRadius: Metrics.itemRadius, style: .continuous))
            // The text, not the fill, aligns with the other content of the card.
            .padding(.horizontal, isIcon ? -4 : -6).padding(.vertical, -4)
    }
}

extension ButtonStyle where Self == BoxButtonStyle {
    static var outlined: BoxButtonStyle { BoxButtonStyle(kind: .outlined) }
    static var filled: BoxButtonStyle { BoxButtonStyle(kind: .filled) }
    static var quiet: BoxButtonStyle { BoxButtonStyle(kind: .quiet) }
}

extension ButtonStyle where Self == CardActionStyle {
    static var cardAction: CardActionStyle { CardActionStyle() }
    static var icon: CardActionStyle { CardActionStyle(isIcon: true) }
}

/// The label of a menu button. A menu with a button style of the app does not show an arrow itself.
struct MenuLabel: View {
    let title: String
    var systemImage: String?

    var body: some View {
        HStack(spacing: 6) {
            if let systemImage { Label(title, systemImage: systemImage) } else { Text(title) }
            Image(systemName: "chevron.down").imageScale(.small).foregroundStyle(.secondary).accessibilityHidden(true)
        }
    }
}

/// A button with an icon, a title and an optional count. While it is busy, a spinner takes the place of the icon, so nothing moves.
/// The button style sets its look. In a narrow place, `.labelStyle(.iconOnly)` hides the title and the count.
struct ActionButton: View {
    let title: String
    let systemImage: String
    var count = 0
    var isBusy = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label {
                HStack(spacing: 6) {
                    Text(title)
                    if count > 0 { CountBadge(count: count) }
                }
            } icon: {
                Image(systemName: systemImage).opacity(isBusy ? 0 : 1)
                    .overlay { if isBusy { ProgressView().controlSize(.mini) } }
            }
        }
        .disabled(isBusy)
        .accessibilityLabel(title)
        .accessibilityValue(isBusy ? "In progress" : count > 0 ? "\(count)" : "")
    }
}

/// A small gray box with a number, for example after the title of a card.
struct CountBadge: View {
    let count: String

    init(count: Int) { self.count = "\(count)" }
    init(text: String) { count = text }

    var body: some View {
        Text(count).font(.caption.weight(.medium).monospacedDigit())
            .padding(.horizontal, 6).padding(.vertical, 2)
            .background(.secondary.opacity(0.15), in: RoundedRectangle(cornerRadius: Metrics.badgeRadius, style: .continuous))
    }
}

/// The **×** of a bar or a toast.
struct CloseButton: View {
    var title = "Close"
    let action: () -> Void

    var body: some View {
        Button(title, systemImage: "xmark", action: action)
            .labelStyle(.iconOnly)
            .buttonStyle(.icon)
            .foregroundStyle(.secondary)
            .help(title)
    }
}
