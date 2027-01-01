import SwiftUI

/// A small text field that filters a list or searches while the user types. Escape or the clear button empties it.
struct FilterField: View {
    @Binding var text: String
    var prompt = "Filter"
    /// The field takes the keyboard focus each time this count changes.
    var focusRequests = 0
    @FocusState private var focused: Bool

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary).accessibilityHidden(true)
            // In a form, the title is a label before the field and the text is at the right.
            TextField(prompt, text: $text, prompt: Text(prompt))
                .labelsHidden()
                .multilineTextAlignment(.leading)
                .textFieldStyle(.plain)
                .focused($focused)
                .onChange(of: focusRequests) { focused = true }
                .onExitCommand { text = "" }
            if !text.isEmpty {
                Button { text = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear")
            }
        }
        .font(.body.weight(.regular))
        .padding(.horizontal, 7)
        .frame(height: 26)
        .background(.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: Metrics.itemRadius, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Metrics.itemRadius, style: .continuous).strokeBorder(.tint).opacity(focused ? 1 : 0))
    }
}
