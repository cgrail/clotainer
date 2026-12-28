import AppKit
import SwiftUI

/// The picture of a person on GitHub, or the first letter of the name.
struct Avatar: View {
    let name: String
    let url: URL?
    let size: CGFloat
    @State private var loaded: NSImage?

    var body: some View {
        Group {
            if let image = url.flatMap({ AvatarImages.images[$0] }) ?? loaded {
                Image(nsImage: image).resizable()
            } else {
                Text(name.prefix(1).uppercased()).font(.system(size: size * 0.5, weight: .semibold))
                    // Not `.secondary`: on the selection color, it would be white on white.
                    .foregroundStyle(Color(nsColor: .secondaryLabelColor))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(.quaternary).background(Color(nsColor: .controlBackgroundColor))
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .accessibilityHidden(true)
        .task(id: url) { loaded = await AvatarImages.image(at: url) }
    }
}

/// Keeps the pictures, so that a list shows them at once when it scrolls, and loads each one only one time.
@MainActor
private enum AvatarImages {
    static var images: [URL: NSImage] = [:]
    private static var loads: [URL: Task<Data?, Never>] = [:]

    static func image(at url: URL?) async -> NSImage? {
        guard let url, url.scheme == "https" else { return nil }
        if let image = images[url] { return image }
        let load = loads[url] ?? Task { try? await URLSession.shared.data(from: url).0 }
        loads[url] = load
        let image = await load.value.flatMap(NSImage.init(data:))
        // Without a picture, for example offline, the next row tries again.
        loads[url] = nil
        images[url] = image
        return image
    }
}
