import Foundation

/// The size of an image in a viewer. A zoom of 1 shows the whole image.
public struct ImageZoom: Equatable, Sendable {
    public static let range = 1.0...20.0

    /// The size of the whole image in the box. A small image stays small.
    public let fitted: CGSize
    /// The zoom that shows the image as wide as the box, so that the text of a long page is readable. 2 if the image is that wide already.
    public let readable: Double

    public init(image: CGSize, box: CGSize) {
        guard image.width > 0, image.height > 0, box.width > 0, box.height > 0 else {
            (fitted, readable) = (.zero, 1)
            return
        }
        let scale = min(1, box.width / image.width, box.height / image.height)
        fitted = CGSize(width: image.width * scale, height: image.height * scale)
        let wide = min(image.width, box.width) / fitted.width
        readable = wide > 1.05 ? Self.clamped(wide) : 2
    }

    public static func clamped(_ zoom: Double) -> Double { min(max(zoom, range.lowerBound), range.upperBound) }
}
