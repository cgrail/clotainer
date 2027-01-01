import SwiftUI

/// The header of a page: its icon, its name, the lines under the name, and the controls at the right.
struct PageHeader<Accessory: View, Details: View, Trailing: View>: View {
    private let title: String
    private let systemImage: String
    private let accessory: Accessory
    private let details: Details
    private let trailing: Trailing

    /// `accessory` is next to the name, and `details` are below it.
    init(_ title: String, systemImage: String,
         @ViewBuilder accessory: () -> Accessory = { EmptyView() },
         @ViewBuilder details: () -> Details = { EmptyView() },
         @ViewBuilder trailing: () -> Trailing = { EmptyView() }) {
        self.title = title
        self.systemImage = systemImage
        self.accessory = accessory()
        self.details = details()
        self.trailing = trailing()
    }

    var body: some View {
        HStack(spacing: Metrics.groupGap) {
            HStack(spacing: 12) {
                PageIcon(systemImage: systemImage)
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 12) {
                        Text(title).font(.title2.weight(.semibold)).lineLimit(1).accessibilityAddTraits(.isHeader)
                            // So the accessory gets all of the other width, not only an equal part.
                            .layoutPriority(1)
                        accessory
                    }
                    details
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            trailing
        }
    }
}

/// The icon at the start of a page header: a white symbol on a tile in the accent color.
struct PageIcon: View {
    @Environment(\.theme) private var theme
    let systemImage: String

    var body: some View {
        Image(systemName: systemImage)
            .font(.system(size: 18, weight: .medium))
            .foregroundStyle(theme.onAccent)
            .frame(width: 40, height: 40)
            .background(theme.accent, in: RoundedRectangle(cornerRadius: Metrics.controlRadius, style: .continuous))
            .accessibilityHidden(true)
    }
}
