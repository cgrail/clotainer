import SwiftUI

/// The buttons of the app: a light gray box (`soft`), or a dark one for the main action of a page (`filled`).
/// `ContentView` sets `soft` for all pages, so a button needs a style only when it looks different.
struct BoxButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.controlSize) private var controlSize
    var isFilled = false

    func makeBody(configuration: Configuration) -> some View {
        let isLarge = controlSize == .large
        let label = configuration.label
            .fontWeight(.medium)
            .lineLimit(1)
            .padding(.horizontal, isLarge ? 12 : 10)
            .frame(minHeight: isLarge ? 32 : 26)
        Group {
            if isFilled {
                label.filledBox(cornerRadius: 6)
            } else {
                label.hoverFill().background(.secondary.opacity(0.12), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
            }
        }
        .opacity(configuration.isPressed || !isEnabled ? 0.5 : 1)
    }
}

/// A button in a card that stays in the app: plain text that lights up under the pointer. A link that opens the browser is blue.
struct CardActionStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed || !isEnabled ? 0.5 : 1)
            .padding(.horizontal, 6).padding(.vertical, 4)
            .hoverFill()
            // The text, not the fill, aligns with the other content of the card.
            .padding(.horizontal, -6).padding(.vertical, -4)
    }
}

/// The label of a menu button. A menu with a button style of the app does not show an arrow itself.
struct MenuLabel: View {
    let title: String

    var body: some View {
        HStack(spacing: 6) { Text(title); Image(systemName: "chevron.down").imageScale(.small) }
    }
}

extension ButtonStyle where Self == BoxButtonStyle {
    static var soft: BoxButtonStyle { BoxButtonStyle() }
    static var filled: BoxButtonStyle { BoxButtonStyle(isFilled: true) }
}

extension ButtonStyle where Self == CardActionStyle {
    static var cardAction: CardActionStyle { CardActionStyle() }
}

extension View {
    /// The box of the main action: the color of the text, with text in the color of the page. So it is dark on a light page, and light on a dark one.
    func filledBox(cornerRadius: CGFloat) -> some View { modifier(FilledBox(cornerRadius: cornerRadius)) }
}

private struct FilledBox: ViewModifier {
    @Environment(\.theme) private var theme
    @Environment(\.isEnabled) private var isEnabled
    let cornerRadius: CGFloat
    @State private var isHovered = false

    func body(content: Content) -> some View {
        content
            .foregroundStyle(theme.cardPage)
            .background(Color.primary.opacity(isHovered && isEnabled ? 0.85 : 1), in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .contentShape(Rectangle())
            .onHover { isHovered = $0 }
    }
}
