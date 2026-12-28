import SwiftUI
import WorkspaceCore

/// The logo over the window when the app starts. The app loads behind it. It goes after a moment or with a click.
struct SplashView: View {
    @Binding var isShown: Bool

    var body: some View {
        if isShown {
            Image("Logo")
                .resizable()
                .scaledToFit()
                .frame(maxWidth: 520)
                .padding(40)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                // Like the image, also in dark mode.
                .background(.white)
                .contentShape(.rect)
                .onTapGesture { hide() }
                .accessibilityLabel(AppFolders.title)
                .transition(.opacity)
                .task {
                    try? await Task.sleep(for: .seconds(1.0))
                    hide()
                }
        }
    }

    private func hide() {
        withAnimation(.easeOut(duration: 0.4)) { isShown = false }
    }
}

/// The window of **About clotainer**. The standard one shows an image only as small as an icon.
struct AboutView: View {
    static let windowID = "about"

    var body: some View {
        let info = Bundle.main.infoDictionary
        VStack(spacing: 16) {
            Image("Logo").resizable().scaledToFit().frame(width: 400)
                .accessibilityLabel(AppFolders.title)
            Text("Version \(info?["CFBundleShortVersionString"] as? String ?? "") (\(info?["CFBundleVersion"] as? String ?? ""))")
                .foregroundStyle(.black)
                .textSelection(.enabled)
            Link("GitHub Repository", destination: URL(string: "https://github.com/cgrail/clotainer")!)
            // Only a release has it: `scripts/make-dmg.sh` sets it.
            if let commit = info?["GitCommit"] as? String, !commit.isEmpty {
                Link("Commit \(commit.prefix(7))", destination: URL(string: "https://github.com/cgrail/clotainer/commit/\(commit)")!)
            }
        }
        .padding(24)
        .background(.white)
    }
}

/// Opens the window of `AboutView`. A view, because only a view has `openWindow`.
struct AboutButton: View {
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Button("About clotainer") { openWindow(id: AboutView.windowID) }
    }
}
