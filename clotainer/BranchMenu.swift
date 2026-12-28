import SwiftUI

/// The branch in the header of **Overview**. A click lists the other branches, and a click on one switches the folder to it.
struct BranchMenu: View {
    @Environment(\.theme) private var theme
    let branch: String?
    let others: [String]
    let select: (String) -> Void

    var body: some View {
        Menu {
            Section("Switch to Branch") {
                ForEach(others, id: \.self) { name in
                    Button(name) { select(name) }
                }
            }
        } label: {
            HStack(spacing: 6) {
                Label(branch ?? "detached", systemImage: "arrow.triangle.branch").lineLimit(1)
                if !others.isEmpty { Image(systemName: "chevron.down").imageScale(.small) }
            }
            .foregroundStyle(.tint)
            .padding(.horizontal, 4)
            .chip(theme.accent)
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .disabled(others.isEmpty)
        .help("Switch this folder to another branch")
    }
}
