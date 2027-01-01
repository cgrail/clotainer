import SwiftUI

/// A screenshot of a task in the size of the window. The arrows show the other screenshots of the task.
/// A sub view of the overview or a project page, with **Back** in the toolbar.
struct ScreenshotView: View {
    @Environment(\.theme) private var theme
    @Environment(AppModel.self) private var model
    let preview: ScreenshotPreview

    var body: some View {
        let file = preview.files[preview.index]
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 16) {
                PageIcon(systemImage: "photo")
                VStack(alignment: .leading, spacing: 8) {
                    Text(file.lastPathComponent).font(.title.weight(.semibold)).lineLimit(1)
                    FolderLine(path: file.path)
                }
            }
            AsyncImage(url: file) { $0.resizable().scaledToFit() } placeholder: { ProgressView() }
                .accessibilityLabel(file.lastPathComponent)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            if preview.files.count > 1 {
                HStack(spacing: 12) {
                    arrow("Previous", systemImage: "chevron.left", to: preview.index - 1).keyboardShortcut(.leftArrow, modifiers: [])
                    Text("\(preview.index + 1) of \(preview.files.count)").monospacedDigit().foregroundStyle(.secondary)
                    arrow("Next", systemImage: "chevron.right", to: preview.index + 1).keyboardShortcut(.rightArrow, modifiers: [])
                }
                .frame(maxWidth: .infinity)
            }
        }
        .padding(24)
        .background(theme.cardPage)
    }

    private func arrow(_ title: String, systemImage: String, to index: Int) -> some View {
        Button(title, systemImage: systemImage) { model.tasks.screenshots?.index = index }
            .labelStyle(.iconOnly)
            .disabled(!preview.files.indices.contains(index))
            .help("\(title) screenshot")
    }
}
