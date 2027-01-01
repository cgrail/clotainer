import XCTest
@testable import WorkspaceCore

final class ImageZoomTests: XCTestCase {
    func testALongPageFitsAndZoomsToItsWidth() {
        let zoom = ImageZoom(image: CGSize(width: 1000, height: 5000), box: CGSize(width: 800, height: 500))
        XCTAssertEqual(zoom.fitted, CGSize(width: 100, height: 500))
        XCTAssertEqual(zoom.readable, 8)
    }

    func testASmallOrWideImageZoomsToDouble() {
        let small = ImageZoom(image: CGSize(width: 50, height: 40), box: CGSize(width: 800, height: 500))
        XCTAssertEqual(small, ImageZoom(image: CGSize(width: 50, height: 40), box: CGSize(width: 400, height: 400)))
        XCTAssertEqual(small.fitted, CGSize(width: 50, height: 40))
        XCTAssertEqual(small.readable, 2)
        XCTAssertEqual(ImageZoom(image: CGSize(width: 1600, height: 100), box: CGSize(width: 800, height: 500)).readable, 2)
    }

    func testTheZoomHasLimitsAlsoWithoutASize() {
        XCTAssertEqual([0.2, 3, 99].map(ImageZoom.clamped), [1, 3, 20])
        XCTAssertEqual(ImageZoom(image: .zero, box: CGSize(width: 800, height: 500)).fitted, .zero)
    }
}
