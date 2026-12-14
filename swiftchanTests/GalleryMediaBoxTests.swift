import XCTest
import FourChan
@testable import swiftchan

/// The numbers are the ones a closed iPhone Duo reports for the gallery (iOS 27.2): the outer
/// display's safe area stops 84 pt short of its trailing edge, and the strip beyond it holds
/// the camera.
@MainActor
final class GalleryMediaBoxTests: XCTestCase {
    private let bounds = CGRect(x: 0, y: 0, width: 466, height: 644)
    private let safeArea = CGRect(x: 0, y: 0, width: 382, height: 644)
    private let camera = CGRect(x: 399.67, y: 29.33, width: 37, height: 37)
    private let strip = CGRect(x: 382, y: 0, width: 84, height: 82)

    private func box(_ aspectRatio: CGFloat?, occlusions: [CGRect]?) -> CGRect {
        GalleryMediaBox.frame(in: bounds, safeArea: safeArea, occlusions: occlusions, aspectRatio: aspectRatio)
    }

    func testLandscapeMediaUsesTheWholeWidthBecauseItSitsBelowTheCamera() {
        XCTAssertEqual(box(4.0 / 3.0, occlusions: [camera, strip]), bounds)
        let fitted = GalleryMediaBox.fitted(4.0 / 3.0, in: bounds)
        XCTAssertEqual(fitted.width, 466, accuracy: 0.01)
        XCTAssertEqual(fitted.minY, 147.25, accuracy: 0.01)
    }

    func testPortraitMediaUsesTheWholeWidthBelowTheCameraWhenThatIsLarger() {
        let band = CGRect(x: 0, y: 82, width: 466, height: 562)
        XCTAssertEqual(box(3.0 / 4.0, occlusions: [camera, strip]), band)
        let fitted = GalleryMediaBox.fitted(3.0 / 4.0, in: band)
        XCTAssertEqual(fitted.width, 421.5, accuracy: 0.01)
        XCTAssertGreaterThan(fitted.width, GalleryMediaBox.fitted(3.0 / 4.0, in: safeArea).width)
        XCTAssertFalse(fitted.intersects(camera))
    }

    func testTallMediaStaysInTheSafeAreaWhereItIsLarger() {
        XCTAssertEqual(box(9.0 / 16.0, occlusions: [camera, strip]), safeArea)
    }

    func testMediaNeverGoesUnderTheCamera() {
        for aspectRatio: CGFloat in [0.2, 0.46, 0.5625, 0.6, 0.75, 0.9, 1, 1.2, 4.0 / 3.0, 16.0 / 9.0, 3] {
            let fitted = GalleryMediaBox.fitted(aspectRatio, in: box(aspectRatio, occlusions: [camera, strip]))
            XCTAssertFalse(fitted.intersects(camera), "aspect ratio \(aspectRatio) is under the camera")
            XCTAssertFalse(fitted.intersects(strip), "aspect ratio \(aspectRatio) is under the status strip")
            let inSafeArea = GalleryMediaBox.fitted(aspectRatio, in: safeArea)
            XCTAssertGreaterThanOrEqual(fitted.width * fitted.height, inSafeArea.width * inSafeArea.height - 0.01,
                                        "aspect ratio \(aspectRatio) got smaller than the safe area gives it")
        }
    }

    func testMediaOfUnknownShapeStaysInTheSafeArea() {
        XCTAssertEqual(box(nil, occlusions: [camera, strip]), safeArea)
        XCTAssertEqual(box(0, occlusions: [camera, strip]), safeArea)
        XCTAssertEqual(box(.infinity, occlusions: [camera, strip]), safeArea)
    }

    func testMediaStaysInTheSafeAreaWhenTheSystemDoesNotSayWhatIsCovered() {
        XCTAssertEqual(box(4.0 / 3.0, occlusions: nil), safeArea)
    }

    func testAPageWithNothingOutsideTheSafeAreaIsLeftAlone() {
        let page = CGRect(x: 0, y: 0, width: 393, height: 759)
        XCTAssertEqual(GalleryMediaBox.frame(in: page, safeArea: page, occlusions: nil, aspectRatio: nil), page)
        XCTAssertEqual(GalleryMediaBox.frame(in: page, safeArea: page, occlusions: [], aspectRatio: 0.75), page)
    }

    func testTheStripOnTheLeadingEdgeIsUsedTheSameWay() {
        let safeArea = CGRect(x: 84, y: 0, width: 382, height: 644)
        let occlusions = [CGRect(x: 29.33, y: 29.33, width: 37, height: 37), CGRect(x: 0, y: 0, width: 84, height: 82)]
        func box(_ aspectRatio: CGFloat) -> CGRect {
            GalleryMediaBox.frame(in: bounds, safeArea: safeArea, occlusions: occlusions, aspectRatio: aspectRatio)
        }
        XCTAssertEqual(box(4.0 / 3.0), bounds)
        XCTAssertEqual(box(3.0 / 4.0), CGRect(x: 0, y: 82, width: 466, height: 562))
        XCTAssertEqual(box(9.0 / 16.0), safeArea)
    }

    func testPageGeometryGivesPagesTheBoxInTheirOwnCoordinates() {
        let geometry = GalleryPageGeometry()
        XCTAssertNil(geometry.mediaBox(aspectRatio: 0.75), "nothing is measured yet")

        geometry.pager = bounds
        geometry.safeArea = safeArea
        geometry.occlusions = [camera, strip]
        XCTAssertNil(geometry.mediaBox(aspectRatio: 4.0 / 3.0), "media that fills the page needs no box")
        XCTAssertEqual(geometry.mediaBox(aspectRatio: 3.0 / 4.0), CGRect(x: 0, y: 82, width: 466, height: 562))
        XCTAssertEqual(geometry.mediaBox(aspectRatio: 9.0 / 16.0), safeArea)

        // An ordinary iPhone: the pager is the safe area, wherever that sits on the display.
        geometry.pager = CGRect(x: 0, y: 62, width: 402, height: 778)
        geometry.safeArea = geometry.pager
        geometry.occlusions = nil
        XCTAssertNil(geometry.mediaBox(aspectRatio: 3.0 / 4.0))
        XCTAssertNil(geometry.mediaBox(aspectRatio: nil))
    }

    func testControlsOverMediaStayOutOfTheStripThePictureUses() {
        let geometry = GalleryPageGeometry()
        XCTAssertEqual(geometry.mediaOverhang(aspectRatio: 16.0 / 9.0), .zero, "nothing is measured yet")
        geometry.pager = bounds
        geometry.safeArea = safeArea
        geometry.occlusions = [camera, strip]
        let besideTheStrip = UIEdgeInsets(top: 0, left: 0, bottom: 0, right: 84)
        XCTAssertEqual(geometry.mediaOverhang(aspectRatio: 16.0 / 9.0), besideTheStrip, "a wide video fills the page")
        XCTAssertEqual(geometry.mediaOverhang(aspectRatio: 3.0 / 4.0), besideTheStrip, "a portrait one uses the width below the camera")
        XCTAssertEqual(geometry.mediaOverhang(aspectRatio: 9.0 / 16.0), .zero, "a tall one is already in the safe area")
        XCTAssertEqual(geometry.mediaOverhang(aspectRatio: nil), .zero)

        // The strip on the other side.
        geometry.safeArea = CGRect(x: 84, y: 0, width: 382, height: 644)
        geometry.occlusions = [CGRect(x: 29.33, y: 29.33, width: 37, height: 37), CGRect(x: 0, y: 0, width: 84, height: 82)]
        XCTAssertEqual(geometry.mediaOverhang(aspectRatio: 16.0 / 9.0), UIEdgeInsets(top: 0, left: 84, bottom: 0, right: 0))

        // An ordinary iPhone: the pager is the safe area, so controls are where they were.
        geometry.pager = CGRect(x: 0, y: 62, width: 402, height: 778)
        geometry.safeArea = geometry.pager
        geometry.occlusions = nil
        XCTAssertEqual(geometry.mediaOverhang(aspectRatio: 16.0 / 9.0), .zero)
        XCTAssertEqual(geometry.mediaOverhang(aspectRatio: nil), .zero)
    }

    func testThreadMediaCarriesTheShapeThePostReports() async throws {
        let posts = #"[{"no":1,"tim":1700000000001,"ext":".jpg","w":900,"h":1200},{"no":2,"tim":1700000000002,"ext":".png"},{"no":3,"tim":1700000000003,"ext":".jpg","w":1600,"h":0}]"#
        let response = try JSONDecoder().decode(ChanThread.self, from: Data("{\"posts\":\(posts)}".utf8))
        let model = ThreadViewModel(boardName: "biz", id: 1, fetchThread: { _, _, _ in response })
        await model.getPosts()
        XCTAssertEqual(model.media.count, 3)
        XCTAssertEqual(try XCTUnwrap(model.media[0].aspectRatio), 0.75, accuracy: 0.0001)
        XCTAssertNil(model.media[1].aspectRatio, "a post without a size has no shape")
        XCTAssertNil(model.media[2].aspectRatio, "a zero height is not a shape")
    }
}
