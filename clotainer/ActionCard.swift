import SwiftUI

/// The label of an action in the look of the buttons of GitHub Desktop:
/// an icon, a title with a line under it, and an optional badge at the right.
struct ActionCardLabel: View {
    @Environment(\.theme) private var theme
    let systemImage: String
    let title: String
    let detail: String
    var badge: String?
    var isBusy = false
    /// Text in the color of the page, for the fill of the main action.
    var isPrimary = false

    var body: some View {
        HStack(spacing: 12) {
            if isBusy {
                ProgressView().controlSize(.small).frame(width: 20)
            } else {
                Image(systemName: systemImage).font(.title3).frame(width: 20)
                    .foregroundStyle(isPrimary ? theme.cardPage : Color.secondary)
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(title).fontWeight(.medium).lineLimit(1)
                Text(detail).font(.caption).lineLimit(1)
                    .foregroundStyle(isPrimary ? theme.cardPage.opacity(0.85) : Color.secondary)
            }
            Spacer(minLength: 0)
            if let badge {
                Text(badge)
                    .font(.caption.weight(.semibold).monospacedDigit())
                    .padding(.horizontal, 6).padding(.vertical, 2)
                    .background(isPrimary ? theme.cardPage.opacity(0.2) : Color.secondary.opacity(0.12), in: RoundedRectangle(cornerRadius: 4, style: .continuous))
            }
        }
        .foregroundStyle(isPrimary ? theme.cardPage : Color.primary)
        .padding(.horizontal, 12).padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }
}

/// A button of the header of a page. All pages show their actions as a row of these, under the name.
struct ActionCardButton: View {
    let systemImage: String
    let title: String
    let detail: String
    var badge: String?
    var isBusy = false
    /// The main action of the page, with a dark fill. A page has one at most.
    var isPrimary = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ActionCardLabel(systemImage: systemImage, title: title, detail: detail, badge: badge, isBusy: isBusy, isPrimary: isPrimary)
        }
        .buttonStyle(.plain)
        .actionCard(isPrimary: isPrimary)
        .disabled(isBusy)
    }
}

extension View {
    /// The box around an action card, which fills the width of its column: a thin border, or a fill for the main action.
    func actionCard(isPrimary: Bool = false) -> some View {
        modifier(ActionCardBox(isPrimary: isPrimary))
    }
}

private struct ActionCardBox: ViewModifier {
    let isPrimary: Bool

    func body(content: Content) -> some View {
        if isPrimary {
            content.filledBox(cornerRadius: 10)
        } else {
            content
                .hoverFill(cornerRadius: 10)
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(.separator))
        }
    }
}
