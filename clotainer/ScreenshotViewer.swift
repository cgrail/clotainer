import AppKit
import SwiftUI
import WorkspaceCore

/// A large screenshot below the small ones of a task. ← and → show the others, + and − zoom, and Esc closes it.
struct ScreenshotViewer: View {
    let files: [URL]
    /// The screenshot that shows. `nil` closes the viewer.
    @Binding var shown: URL?
    @State private var image: NSImage?
    @State private var zoom = 1.0
    /// The zoom at the start of a pinch.
    @State private var pinchStart: Double?
    @FocusState private var isFocused: Bool

    var body: some View {
        if let file = shown, let index = files.firstIndex(of: file) {
            VStack(spacing: 8) {
                controls(file, index: index)
                GeometryReader { proxy in
                    let size = ImageZoom(image: image?.size ?? .zero, box: proxy.size)
                    ScrollView([.horizontal, .vertical]) {
                        if let image {
                            Image(nsImage: image).resizable()
                                .frame(width: size.fitted.width * zoom, height: size.fitted.height * zoom)
                                .accessibilityLabel(file.lastPathComponent)
                                .frame(minWidth: proxy.size.width, minHeight: proxy.size.height)
                                .contentShape(Rectangle())
                                .onTapGesture(count: 2) { withAnimation { zoom = zoom > 1 ? 1 : size.readable } }
                                .help("Double-click to zoom")
                        }
                    }
                    .scrollBounceBehavior(.basedOnSize, axes: [.horizontal, .vertical])
                    .defaultScrollAnchor(.top)
                    // A new screenshot starts at its top.
                    .id(file)
                    .simultaneousGesture(MagnifyGesture()
                        .onChanged { value in
                            let start = pinchStart ?? zoom
                            pinchStart = start
                            zoom = ImageZoom.clamped(start * value.magnification)
                        }
                        .onEnded { _ in pinchStart = nil })
                }
                .frame(height: 560)
            }
            .padding(12)
            .background(Color.secondary.opacity(0.06), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .focusable()
            .focused($isFocused)
            .focusEffectDisabled()
            .onKeyPress(.leftArrow) { show(index - 1) }
            .onKeyPress(.rightArrow) { show(index + 1) }
            .onKeyPress(characters: CharacterSet(charactersIn: "+=-")) { press in
                zoom(by: press.characters == "-" ? 1 / 1.5 : 1.5)
                return .handled
            }
            .task(id: file) { await load(file) }
        }
    }

    private func load(_ file: URL) async {
        zoom = 1
        isFocused = true
        // A sandbox can write the folder, so the app reads only a normal file, and not on the main thread.
        let data = await Task.detached { () -> Data? in
            ProjectFile.readStart(file.path) == nil ? nil : try? Data(contentsOf: file)
        }.value
        guard !Task.isCancelled else { return }
        image = data.flatMap { NSImage(data: $0) }
    }

    private func controls(_ file: URL, index: Int) -> some View {
        HStack(spacing: 14) {
            Text(file.lastPathComponent).fontWeight(.medium).lineLimit(1).truncationMode(.middle)
            button("Show in Finder", "arrow.up.forward.square") { NSWorkspace.shared.activateFileViewerSelecting([file]) }
            Spacer()
            if files.count > 1 {
                button("Previous (←)", "chevron.left") { _ = show(index - 1) }.disabled(index == 0)
                Text("\(index + 1) of \(files.count)").monospacedDigit().foregroundStyle(.secondary)
                button("Next (→)", "chevron.right") { _ = show(index + 1) }.disabled(index + 1 == files.count)
                Spacer()
            }
            button("Zoom Out (−)", "minus.magnifyingglass") { zoom(by: 1 / 1.5) }.disabled(zoom <= ImageZoom.range.lowerBound)
            button("Zoom In (+)", "plus.magnifyingglass") { zoom(by: 1.5) }.disabled(zoom >= ImageZoom.range.upperBound)
            button("Close (Esc)", "xmark") { shown = nil }.keyboardShortcut(.cancelAction)
        }
    }

    private func button(_ title: String, _ systemImage: String, action: @escaping () -> Void) -> some View {
        Button(title, systemImage: systemImage, action: action)
            .labelStyle(.iconOnly)
            .buttonStyle(.cardAction)
            .help(title)
    }

    private func show(_ index: Int) -> KeyPress.Result {
        if files.indices.contains(index) { shown = files[index] }
        return .handled
    }

    private func zoom(by factor: Double) { withAnimation { zoom = ImageZoom.clamped(zoom * factor) } }
}
