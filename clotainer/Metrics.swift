import CoreGraphics

/// The sizes and gaps of all views. Use these names, not numbers, so that the views stay the same.
enum Metrics {
    /// The height of a button in a toolbar, a header, a card or a footer.
    static let controlHeight: CGFloat = 32
    /// The height with `.controlSize(.small)`: a button in a row, a bar or next to a text field.
    static let smallControlHeight: CGFloat = 24
    static let toolbarHeight: CGFloat = 48

    /// Cards and panels.
    static let cardRadius: CGFloat = 12
    /// Buttons, input fields and boxes in a card.
    static let controlRadius: CGFloat = 8
    /// Chips, tabs, and the fill under the pointer.
    static let itemRadius: CGFloat = 6
    /// Counts and the smallest rows.
    static let badgeRadius: CGFloat = 4

    /// Between the controls of one group.
    static let itemGap: CGFloat = 8
    /// Between two groups, and between the header and the content of a page.
    static let groupGap: CGFloat = 16
    static let cardGap: CGFloat = 12
    static let cardPadding: CGFloat = 16
    static let pagePadding: CGFloat = 24
}
