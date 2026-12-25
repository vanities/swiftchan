import XCTest

@MainActor
final class BrowsingUITests: XCTestCase {
    func testCatalogOpensThreadsFullScreenAndReturnsToGrid() {
        let app = launchThreadFixture(extraArguments: ["--ui-catalog-grid-fixture", "--ui-media-fixture"])
        openGridCatalog(in: app)
        if app.windows.firstMatch.frame.width < 580 { assertTwoCatalogColumns(in: app) }
        let catalog = app.scrollViews["Catalog Threads"]
        let last = app.buttons["CatalogThread1200"]
        for _ in 0..<8 {
            if last.isHittable { break }
            catalog.swipeUp()
        }
        XCTAssertTrue(last.isHittable)
        captureCatalogNavigation(app, "fullscreen_01_scrolled_catalog")
        last.tap()
        assertFullScreenThread(in: app, postID: 1200)
        captureCatalogNavigation(app, "fullscreen_02_selected_thread")
        returnToCatalog(in: app)
        XCTAssertTrue(last.waitForExistence(timeout: 10))
        XCTAssertTrue(last.isHittable, "Back should retain the catalog's scroll position.")
        captureCatalogNavigation(app, "fullscreen_03_returned_catalog")
    }

    func testDuoCatalogGridExpandsAndRefoldsThenOpensThreadFullScreen() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["CATALOG_GRID_CAPTURE"] == "1",
                          "Run on a partially folded Duo with native hinge control.")
        let app = launchThreadFixture(extraArguments: ["--ui-catalog-grid-fixture", "--ui-media-fixture"])
        openGridCatalog(in: app)
        assertTwoCatalogColumns(in: app)
        captureDuo(app, "fullscreen_grid_01_folded_catalog")
        print("CATALOG_GRID_READY_TO_UNFOLD")
        let third = app.buttons["CatalogThread300"]
        let first = app.buttons["CatalogThread100"]
        let expanded = NSPredicate { _, _ in third.exists && abs(third.frame.minY - first.frame.minY) < 2 }
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: expanded, object: nil)], timeout: 90), .completed)
        captureDuo(app, "fullscreen_grid_02_flat_catalog")
        app.buttons["CatalogThread200"].tap()
        assertFullScreenThread(in: app, postID: 200)
        captureDuo(app, "fullscreen_grid_03_flat_thread")
        returnToCatalog(in: app)
        XCTAssertTrue(app.buttons["CatalogThread200"].waitForExistence(timeout: 10))
        captureDuo(app, "fullscreen_grid_04_returned_catalog")
        print("CATALOG_GRID_READY_TO_FOLD")
        let refolded = NSPredicate { _, _ in third.exists && third.frame.minY > first.frame.minY + 10 }
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: refolded, object: nil)], timeout: 90), .completed)
        assertTwoCatalogColumns(in: app)
        captureDuo(app, "fullscreen_grid_05_refolded_catalog")
        app.buttons["CatalogThread200"].tap()
        assertFullScreenThread(in: app, postID: 200)
        scrollToReadingAnchor(in: app)
        captureDuo(app, "fullscreen_grid_06_refolded_thread")
        XCUIDevice.shared.press(.home)
        app.activate()
        XCTAssertTrue(app.staticTexts["#205"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["#205"].isHittable)
        XCTAssertFalse(app.buttons["CatalogThread100"].isHittable)
        assertThreadFillsWindow(in: app)
        captureDuo(app, "fullscreen_grid_07_resumed_thread")
        returnToCatalog(in: app)
        assertTwoCatalogColumns(in: app)
        captureDuo(app, "fullscreen_grid_08_back_to_catalog")
    }

    func testTabletopThreadOpensFullScreen() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["DUO_TABLETOP"] == "1",
                          "Requires a verified native horizontal Duo division.")
        let app = launchThreadFixture(extraArguments: ["--ui-media-fixture", "--ui-catalog-grid-fixture"])
        openGridCatalog(in: app)
        app.buttons["CatalogThread100"].tap()
        assertFullScreenThread(in: app, postID: 100)
        captureDuo(app, "tabletop_fullscreen_thread")
        returnToCatalog(in: app)
        assertTwoCatalogColumns(in: app)
    }

    func testDuoFullScreenThreadSurvivesBackgroundActivation() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["DUO_CAPTURE"] == "1",
                          "Run on Duo's inner display.")
        let app = launchThreadFixture(extraArguments: ["--ui-media-fixture", "--ui-catalog-grid-fixture"])
        openGridCatalog(in: app)
        app.buttons["CatalogThread200"].tap()
        assertFullScreenThread(in: app, postID: 200)
        scrollToReadingAnchor(in: app)
        captureDuo(app, "fullscreen_before_background")
        XCUIDevice.shared.press(.home)
        app.activate()
        XCTAssertTrue(app.staticTexts["#205"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["#205"].isHittable)
        assertThreadFillsWindow(in: app)
        captureDuo(app, "fullscreen_after_background")
    }

    func testFoldedCatalogKeepsCardsClearOfVerticalHinge() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["DUO_CAPTURE"] == "1"
                          && ProcessInfo.processInfo.environment["DUO_FOLDED"] == "1",
                          "Run with the Duo's active vertical hinge region.")
        let app = launchThreadFixture(extraArguments: ["--ui-media-fixture", "--ui-catalog-grid-fixture"])
        openGridCatalog(in: app)
        assertTwoCatalogColumns(in: app)
        let first = app.buttons["CatalogThread100"]
        let second = app.buttons["CatalogThread200"]
        XCTAssertGreaterThanOrEqual(second.frame.minX - first.frame.maxX, 40,
                                    "Keep both card columns clear of the active vertical division.")
        captureDuo(app, "folded_catalog_hinge_gutter")
        second.tap()
        assertFullScreenThread(in: app, postID: 200)
    }

    func testFlatDuoPairsBoardsAndShowsFourCatalogCards() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["DUO_CAPTURE"] == "1"
                          && ProcessInfo.processInfo.environment["DUO_FLAT"] == "1",
                          "Run on a fully open Duo, where the fold is flat.")
        // A favorite board moves to its own section, which would split the first row checked below.
        // Quoted, because the argument is read as a property list and a bare [] does not override the saved value.
        let app = launchThreadFixture(extraArguments: ["--ui-media-fixture", "--ui-catalog-grid-fixture", "-favoriteBoards", "\"[]\""])
        // The board identifier lands on a row's texts; the row itself is the button with their label.
        let boards = ["3 - 3DCG", "a - Anime & Manga", "adv - Advice"].map {
            app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", $0)).firstMatch
        }
        XCTAssertTrue(boards[2].waitForExistence(timeout: 10))
        XCTAssertEqual(boards[0].frame.minY, boards[1].frame.minY, accuracy: 2, "Two boards share a row.")
        XCTAssertEqual(boards[0].frame.height, boards[1].frame.height, accuracy: 1, "Both take the taller board's height.")
        XCTAssertGreaterThan(boards[1].frame.minX, boards[0].frame.maxX - 2)
        XCTAssertGreaterThan(boards[2].frame.minY, boards[0].frame.minY + 10)
        captureDuo(app, "flat_boards_pairs")

        openGridCatalog(in: app)
        let cards = [100, 400, 500].map { app.buttons["CatalogThread\($0)"] }
        XCTAssertTrue(cards[2].waitForExistence(timeout: 10))
        XCTAssertEqual(cards[0].frame.minY, cards[1].frame.minY, accuracy: 2, "Four cards share a row.")
        XCTAssertGreaterThan(cards[2].frame.minY, cards[0].frame.minY + 10, "The fifth card starts the next row.")
        XCTAssertGreaterThanOrEqual(cards[0].frame.width, 200)
        captureDuo(app, "flat_catalog_four_cards")
        cards[1].tap()
        assertFullScreenThread(in: app, postID: 400)
        returnToCatalog(in: app)
        XCTAssertEqual(cards[0].frame.minY, cards[1].frame.minY, accuracy: 2, "Still four to a row after Back.")
        XCTAssertGreaterThan(cards[2].frame.minY, cards[0].frame.minY + 10)
    }

    private func openGridCatalog(in app: XCUIApplication) {
        app.buttons["Open Link Button"].tap()
        let field = app.textFields["Open Link URL"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("https://boards.4chan.org/biz/")
        app.buttons["Open Link Confirm"].tap()
        XCTAssertTrue(app.buttons["CatalogThread100"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["CatalogThread200"].waitForExistence(timeout: 10))
    }

    private func assertTwoCatalogColumns(in app: XCUIApplication) {
        let first = app.buttons["CatalogThread100"]
        let second = app.buttons["CatalogThread200"]
        let third = app.buttons["CatalogThread300"]
        XCTAssertTrue(third.waitForExistence(timeout: 10))
        XCTAssertEqual(first.frame.minY, second.frame.minY, accuracy: 2)
        XCTAssertGreaterThan(second.frame.minX, first.frame.maxX - 2)
        XCTAssertGreaterThan(third.frame.minY, first.frame.minY + 10)
        print("CATALOG_GRID_FRAMES: first=\(first.frame); second=\(second.frame); third=\(third.frame)")
    }

    private func assertFullScreenThread(in app: XCUIApplication, postID: Int) {
        XCTAssertTrue(app.staticTexts["#\(postID)"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["CatalogThread100"].isHittable)
        XCTAssertFalse(app.descendants(matching: .any)["BoardThreadWorkspace"].firstMatch.exists)
        assertThreadFillsWindow(in: app)
    }

    private func assertThreadFillsWindow(in app: XCUIApplication) {
        let scroll = app.scrollViews["Thread Posts"]
        XCTAssertTrue(scroll.waitForExistence(timeout: 10))
        let window = app.windows.firstMatch.frame
        XCTAssertGreaterThan(scroll.frame.width, window.width * 0.8)
        XCTAssertGreaterThan(scroll.frame.height, window.height * 0.6)
        print("FULLSCREEN_THREAD_FRAMES: thread=\(scroll.frame); window=\(window)")
    }

    private func returnToCatalog(in app: XCUIApplication) {
        let sideBack = app.buttons["BackButton"].firstMatch
        if sideBack.waitForExistence(timeout: 1) {
            sideBack.tap()
        } else {
            let back = app.navigationBars.buttons.firstMatch
            XCTAssertTrue(back.waitForExistence(timeout: 5))
            back.tap()
        }
    }

    private func scrollToReadingAnchor(in app: XCUIApplication) {
        let anchor = app.staticTexts["#205"]
        for _ in 0..<20 {
            if anchor.isHittable { break }
            app.scrollViews["Thread Posts"].swipeUp()
        }
        XCTAssertTrue(anchor.isHittable)
    }

    private func captureCatalogNavigation(_ app: XCUIApplication, _ name: String) {
        if ProcessInfo.processInfo.environment["DUO_CAPTURE"] == "1" {
            captureDuo(app, name)
        } else {
            attachScreenshot(name)
        }
    }

    func testDuoWalkthroughAndGallery() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["DUO_CAPTURE"] == "1", "Run on an open Duo with TEST_RUNNER_DUO_CAPTURE=1.")
        let app = launchThreadFixture(extraArguments: ["--ui-media-fixture", "--ui-catalog-fixture", "-showGalleryPreview", "YES"])
        captureDuo(app, "01-boards")
        app.buttons["Favorites"].firstMatch.tap()
        captureDuo(app, "02-favorites")
        app.buttons["Settings"].firstMatch.tap()
        captureDuo(app, "03-settings")
        app.buttons["Filters & Highlights"].tap()
        captureDuo(app, "04-filters")
        app.buttons["Boards"].firstMatch.tap()
        app.buttons["Open Link Button"].tap()
        let boardLink = app.textFields["Open Link URL"]
        XCTAssertTrue(boardLink.waitForExistence(timeout: 5))
        boardLink.tap()
        boardLink.typeText("https://boards.4chan.org/biz/")
        app.buttons["Open Link Confirm"].tap()
        XCTAssertTrue(app.buttons["CatalogThread100"].waitForExistence(timeout: 10))
        app.buttons["CatalogThread100"].tap()
        XCTAssertTrue(app.staticTexts["#100"].waitForExistence(timeout: 10))
        assertFullScreenThread(in: app, postID: 100)
        captureDuo(app, "04b-fullscreen-thread")
        returnToCatalog(in: app)
        app.buttons["CatalogThread200"].tap()
        XCTAssertTrue(app.staticTexts["#200"].waitForExistence(timeout: 10))
        captureDuo(app, "04c-fullscreen-second-thread")
        returnToCatalog(in: app)
        returnToCatalog(in: app)
        openFixtureThread(in: app)
        captureDuo(app, "05-thread")
        app.tapThumbnailMedia(0)
        XCTAssertTrue(app.buttons["Close gallery"].waitForExistence(timeout: 10))
        captureDuo(app, "06-gallery")
        app.galleryMediaImage(0).tap()
        captureDuo(app, "07-gallery-filmstrip")
        app.galleryMediaImage(0).swipeUp()
        XCTAssertTrue(app.galleryMediaImage(1).waitForExistence(timeout: 10))
        XCTAssertTrue(app.galleryMediaImage(1).isHittable)
        captureDuo(app, "08-gallery-next-image")
        app.buttons["Close gallery"].tap()
        app.buttons["Follow This General"].tap()
        captureDuo(app, "09-follow-general")
        app.buttons["Cancel"].tap()
        app.buttons["Post Options 101"].tap()
        captureDuo(app, "10-post-actions")
    }

    private func captureDuo(_ app: XCUIApplication, _ name: String) {
        print("DUO_CAPTURE:swiftchan-\(name)")
        Thread.sleep(forTimeInterval: 4)
        attachScreenshot("Duo \(name)")
    }

    func testQuotedPostsPushWithImagesAndNestedRepliesThenReturnToReadingPosition() {
        let app = launchThreadFixture(extraArguments: ["--ui-quote-fixture", "--ui-media-fixture"])
        openFixtureThread(in: app, anchor: "#p105")
        app.links[">>104"].tap()
        XCTAssertTrue(app.navigationBars["#104"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.sheets.firstMatch.exists)
        XCTAssertFalse(app.buttons["Close Quote Preview"].exists)
        XCTAssertTrue(app.thumbnailMediaImage(4).isHittable)
        attachScreenshot("Quoted Post With Image")
        app.tapThumbnailMedia(4)
        XCTAssertTrue(app.buttons["Close gallery"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.galleryMediaImage(3).isHittable)
        app.buttons["Close gallery"].tap()
        app.scrollViews["Post Detail 104"].links[">>103"].tap()
        XCTAssertTrue(app.navigationBars["#103"].waitForExistence(timeout: 5))
        app.scrollViews["Post Detail 103"].links[">>102"].tap()
        XCTAssertTrue(app.navigationBars["#102"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.thumbnailMediaImage(2).isHittable)
        app.buttons["1 REPLY"].tap()
        XCTAssertTrue(app.staticTexts["#103"].waitForExistence(timeout: 5))
        app.buttons["1 REPLY"].tap()
        XCTAssertTrue(app.staticTexts["#104"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.thumbnailMediaImage(4).isHittable)
        attachScreenshot("Nested Replies With Images")
        app.tapThumbnailMedia(4)
        XCTAssertTrue(app.buttons["Close gallery"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.galleryMediaImage(3).isHittable)
        app.buttons["Close gallery"].tap()
        XCTAssertTrue(app.navigationBars["Replies to #103"].waitForExistence(timeout: 5))
        app.links[">>103"].tap()
        XCTAssertTrue(app.navigationBars["#103"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.sheets.firstMatch.exists)
        for _ in 0..<6 { app.navigationBars.buttons.element(boundBy: 0).tap() }
        XCTAssertTrue(app.staticTexts["#105"].isHittable)
        attachScreenshot("Returned To Thread Reading Position")
    }

    func testUnreadNavigationSharesTheBottomJumpMenu() {
        let app = launchThreadFixture(seedProgress: true)
        openFixtureThread(in: app)
        XCTAssertTrue(app.buttons["Thread Jump Menu"].isHittable)
        XCTAssertFalse(app.buttons["Jump To Unread"].exists)
        app.buttons["Thread Jump Menu"].tap()
        XCTAssertTrue(app.buttons["Jump To First Post"].isHittable)
        XCTAssertTrue(app.buttons["Jump To Latest Reply"].isHittable)
        XCTAssertTrue(app.buttons["Jump To Unread"].isHittable)
        attachScreenshot("One Menu For Thread Navigation")
        app.buttons["Jump To Latest Reply"].tap()
        XCTAssertTrue(app.staticTexts["#114"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["#114"].isHittable)
        app.buttons["Thread Jump Menu"].tap()
        XCTAssertFalse(app.buttons["Jump To Unread"].exists)
        app.buttons["Jump To First Post"].tap()
        XCTAssertTrue(app.staticTexts["#100"].isHittable)
    }

    func testImageSearchIsAvailableFromPostsAndPagedGalleryMedia() {
        let app = launchThreadFixture(extraArguments: ["--ui-media-fixture", "-showGalleryPreview", "NO"])
        openFixtureThread(in: app)
        let search = app.buttons["Image Search Post 100"]
        XCTAssertTrue(search.isHittable)
        search.tap()
        assertImageSearchProviders(in: app)
        XCTAssertTrue(app.buttons["Open Original Media"].isHittable)
        attachScreenshot("Post Image Search")
        app.navigationBars.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        app.tapThumbnailMedia(0)
        XCTAssertTrue(app.buttons["Close gallery"].waitForExistence(timeout: 5))
        let position = app.staticTexts["Gallery Position"]
        assertGalleryControlsHidden(in: app)
        attachScreenshot("Gallery Opens Without Search Or Counter")
        app.galleryMediaImage(0).tap()
        XCTAssertTrue(position.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Gallery Image Search"].isHittable)
        XCTAssertEqual(position.label, "Media 1 of 3")
        app.galleryMediaImage(0).tap()
        assertGalleryControlsHidden(in: app)
        app.galleryMediaImage(0).tap()
        app.buttons["Gallery Image Search"].tap()
        assertImageSearchProviders(in: app)
        position.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        app.galleryMediaImage(0).swipeUp()
        XCTAssertTrue(app.galleryMediaImage(1).waitForExistence(timeout: 5))
        assertGalleryControlsHidden(in: app)
        attachScreenshot("Next Gallery Page Has No Search Or Counter")
        app.galleryMediaImage(1).tap()
        XCTAssertTrue(position.waitForExistence(timeout: 5))
        let nextPosition = NSPredicate(format: "label == %@", "Media 2 of 3")
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: nextPosition, object: position)], timeout: 5), .completed)
        app.buttons["Gallery Image Search"].tap()
        assertImageSearchProviders(in: app)
        XCTAssertTrue(app.buttons["Open Original Media"].isHittable)
        attachScreenshot("Search After Gallery Paging")
        app.buttons["Image Search IQDB"].tap()
        let browser = XCUIApplication(bundleIdentifier: "com.apple.mobilesafari")
        XCTAssertTrue(browser.wait(for: .runningForeground, timeout: 10))
        attachScreenshot("Image Search Browser Handoff")
        app.activate()
        XCTAssertTrue(app.buttons["Close gallery"].waitForExistence(timeout: 5))
        XCTAssertEqual(position.label, "Media 2 of 3")
        app.buttons["Close gallery"].tap()
        // Gallery paging returns to the post for the selected media. The first
        // post can now be above the viewport on smaller phones.
        let returnedSearch = app.buttons["Image Search Post 101"]
        let hittable = NSPredicate(format: "hittable == true")
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: hittable, object: returnedSearch)], timeout: 10), .completed)
        attachScreenshot("Paged Gallery Returns To Selected Media Post")
        returnedSearch.tap()
        assertImageSearchProviders(in: app)
    }

    func testPrepareGalleryCaptureOrientation() throws {
        let orientation = ProcessInfo.processInfo.environment["GALLERY_CAPTURE_ORIENTATION"]
        try XCTSkipUnless(orientation == "portrait" || orientation == "landscapeLeft", "Native gallery capture preparation only.")
        prepareGalleryCaptureOrientation()
        let app = launchThreadFixture(extraArguments: ["--ui-media-fixture"])
        assertGalleryCaptureOrientation(in: app)
        print("GALLERY_ORIENTATION_READY")
    }

    func testGalleryTapControlsPreservePreviewZoomAndLongPressActions() {
        prepareGalleryCaptureOrientation()
        let app = launchThreadFixture(extraArguments: ["--ui-media-fixture", "-showGalleryPreview", "YES"])
        assertGalleryCaptureOrientation(in: app)
        openFixtureThread(in: app)
        app.tapThumbnailMedia(0)
        let close = app.buttons["Close gallery"]
        let search = app.buttons["Gallery Image Search"]
        let position = app.staticTexts["Gallery Position"]
        let preview = app.descendants(matching: .any)["Gallery Preview"].firstMatch
        XCTAssertTrue(close.waitForExistence(timeout: 5))
        assertGalleryControlsHidden(in: app)
        XCTAssertFalse(preview.exists)
        captureCatalogNavigation(app, "gallery_01_clean")
        app.galleryMediaImage(0).tap()
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        XCTAssertTrue(preview.exists)
        XCTAssertEqual(position.label, "Media 1 of 3")
        captureCatalogNavigation(app, "gallery_02_controls_revealed")
        app.galleryMediaImage(0).tap()
        assertGalleryControlsHidden(in: app)
        XCTAssertFalse(preview.exists)
        captureCatalogNavigation(app, "gallery_03_controls_hidden")
        let originalWidth = app.galleryMediaImage(0).frame.width
        app.galleryMediaImage(0).doubleTap()
        XCTAssertGreaterThan(app.galleryMediaImage(0).frame.width, originalWidth * 1.5)
        assertGalleryControlsHidden(in: app)
        Thread.sleep(forTimeInterval: 0.6)
        app.galleryMediaImage(0).doubleTap()
        let unzoomed = NSPredicate { _, _ in abs(app.galleryMediaImage(0).frame.width - originalWidth) < 1 }
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: unzoomed, object: nil)], timeout: 5), .completed)
        app.galleryMediaImage(0).press(forDuration: 1)
        XCTAssertTrue(app.buttons["Reverse Image Search"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Open Original"].exists)
        captureCatalogNavigation(app, "gallery_04_long_press_actions")
        close.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        app.galleryMediaImage(0).swipeUp()
        XCTAssertTrue(app.galleryMediaImage(1).waitForExistence(timeout: 5))
        assertGalleryControlsHidden(in: app)
        captureCatalogNavigation(app, "gallery_05_next_page_clean")
        close.tap()
        app.tapThumbnailMedia(1)
        XCTAssertTrue(close.waitForExistence(timeout: 5))
        assertGalleryControlsHidden(in: app)
        close.tap()
    }

    func testVideoGalleryHidesThumbnailSearchUntilTapped() {
        prepareGalleryCaptureOrientation()
        let app = launchThreadFixture(extraArguments: ["--ui-media-fixture", "--ui-video-media-fixture", "-showGalleryPreview", "NO"])
        assertGalleryCaptureOrientation(in: app)
        openFixtureThread(in: app)
        app.tapThumbnailMedia(2)
        let close = app.buttons["Close gallery"]
        XCTAssertTrue(close.waitForExistence(timeout: 5))
        assertGalleryControlsHidden(in: app)
        captureCatalogNavigation(app, "gallery_video_01_clean")
        let media = app.descendants(matching: .any)["2 Gallery Media Image"].firstMatch
        XCTAssertTrue(media.waitForExistence(timeout: 5))
        media.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.4)).tap()
        let search = app.buttons["Gallery Image Search"]
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        XCTAssertEqual(search.label, "Search Thumbnail")
        XCTAssertEqual(app.staticTexts["Gallery Position"].label, "Media 3 of 3")
        XCTAssertTrue(app.sliders.firstMatch.exists)
        captureCatalogNavigation(app, "gallery_video_02_controls_revealed")
        media.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.4)).tap()
        assertGalleryControlsHidden(in: app)
        captureCatalogNavigation(app, "gallery_video_03_controls_hidden")
        close.tap()
        XCTAssertFalse(close.exists)
    }

    func testClosedDuoGalleryUsesTheStripBesideTheCamera() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["DUO_CLOSED_GALLERY"] == "1",
                          "Run on a closed Duo with TEST_RUNNER_DUO_CLOSED_GALLERY=1.")
        let app = launchThreadFixture(extraArguments: ["--ui-media-fixture", "--ui-portrait-media-fixture", "-showGalleryPreview", "NO"])
        openFixtureThread(in: app)
        app.tapThumbnailMedia(0)
        XCTAssertTrue(app.buttons["Close gallery"].waitForExistence(timeout: 10))
        let display = app.windows.firstMatch.frame
        // The closed Duo's camera as the outer display reports it (iOS 27.2), the same rectangle
        // GalleryMediaBoxTests lays out around.
        let camera = CGRect(x: 399.67, y: 29.33, width: 37, height: 37)
        let landscape = app.galleryMediaImage(0).frame
        XCTAssertEqual(landscape.width, display.width, accuracy: 1, "Landscape media spans the display, strip included")
        XCTAssertGreaterThanOrEqual(landscape.minY, camera.maxY, "Landscape media sits below the camera")
        app.galleryMediaImage(0).swipeUp()
        XCTAssertTrue(app.galleryMediaImage(1).waitForExistence(timeout: 10))
        let portrait = app.galleryMediaImage(1).frame
        XCTAssertEqual(portrait.midX, display.midX, accuracy: 1, "Portrait media is centered on the display, not on the safe area")
        XCTAssertGreaterThanOrEqual(portrait.minY, camera.maxY, "Portrait media starts below the camera")
        app.galleryMediaImage(1).swipeUp()
        XCTAssertTrue(app.galleryMediaImage(2).waitForExistence(timeout: 10))
        let tall = app.galleryMediaImage(2).frame
        XCTAssertLessThanOrEqual(tall.maxX, camera.minX, "Tall media stays in the safe area, beside the camera")
        XCTAssertLessThan(tall.width, portrait.width)
        attachScreenshot("Closed Duo Gallery Tall Media")
        print("DUO_CLOSED_GALLERY: display=\(display) landscape=\(landscape) portrait=\(portrait) tall=\(tall)")
    }

    func testClosedDuoVideoControlsStayInTheSafeArea() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["DUO_CLOSED_GALLERY"] == "1",
                          "Run on a closed Duo with TEST_RUNNER_DUO_CLOSED_GALLERY=1.")
        let app = launchThreadFixture(extraArguments: ["--ui-media-fixture", "--ui-video-media-fixture", "-showGalleryPreview", "NO"])
        openFixtureThread(in: app)
        app.tapThumbnailMedia(2)
        XCTAssertTrue(app.buttons["Close gallery"].waitForExistence(timeout: 10))
        let video = app.descendants(matching: .any)["2 Gallery Media Image"].firstMatch
        XCTAssertTrue(video.waitForExistence(timeout: 10))
        let display = app.windows.firstMatch.frame
        XCTAssertEqual(video.frame.width, display.width, accuracy: 1, "The picture spans the display, strip included")
        video.coordinate(withNormalizedOffset: CGVector(dx: 0.4, dy: 0.4)).tap()
        let scrubber = app.sliders.firstMatch
        XCTAssertTrue(scrubber.waitForExistence(timeout: 5))
        // A closed Duo's safe area stops 84 pt short of the display's trailing edge (iOS 27.2).
        let safeAreaEnd = display.maxX - 84
        XCTAssertLessThanOrEqual(scrubber.frame.maxX, safeAreaEnd, "The scrubber stays in the safe area")
        XCTAssertGreaterThan(scrubber.frame.width, 100, "and keeps a usable length")
        attachScreenshot("Closed Duo Gallery Video Controls")
        print("DUO_CLOSED_GALLERY_VIDEO: display=\(display) video=\(video.frame) scrubber=\(scrubber.frame)")
    }

    func testCopyQuoteUsesTheSelectedPostAndKeepsReadingPosition() {
        let app = launchThreadFixture()
        openFixtureThread(in: app, anchor: "#p105")
        app.buttons["Post Options 105"].tap()
        let copy = app.buttons["Copy Selected Post Quote"]
        XCTAssertTrue(copy.waitForExistence(timeout: 5))
        attachScreenshot("Copy Quote Post Action")
        copy.tap()
        XCTAssertFalse(app.sheets.firstMatch.exists)
        XCTAssertTrue(app.staticTexts["#105"].isHittable)
        app.buttons["Post Options 105"].tap()
        app.buttons["Draft Reply To Post"].tap()
        let draft = app.textViews["Reply Draft"]
        XCTAssertTrue(draft.waitForExistence(timeout: 5))
        draft.tap()
        draft.press(forDuration: 1.2)
        let selectAll = app.descendants(matching: .any).matching(identifier: "Select All").firstMatch
        XCTAssertTrue(selectAll.waitForExistence(timeout: 5))
        selectAll.tap()
        draft.typeText("Paste here")
        XCTAssertEqual(draft.value as? String, "Paste here")
        draft.press(forDuration: 1.2)
        let paste = app.descendants(matching: .any).matching(identifier: "Paste").firstMatch
        XCTAssertTrue(paste.waitForExistence(timeout: 5))
        paste.tap()
        XCTAssertTrue((draft.value as? String ?? "").contains(">>105"))
        attachScreenshot("Copied Quote Pasted Into Reply Draft")
    }

    private func assertGalleryCaptureOrientation(in app: XCUIApplication) {
        let orientation = ProcessInfo.processInfo.environment["GALLERY_CAPTURE_ORIENTATION"]
        guard orientation == "portrait" || orientation == "landscapeLeft" else { return }
        let frame = app.windows.firstMatch.frame
        XCTAssertGreaterThan(frame.width, 0)
        XCTAssertGreaterThan(frame.height, 0)
        XCTAssertEqual(frame.height > frame.width, orientation == "portrait")
        print("GALLERY_CAPTURE_WINDOW: \(frame)")
    }

    private func prepareGalleryCaptureOrientation() {
        switch ProcessInfo.processInfo.environment["GALLERY_CAPTURE_ORIENTATION"] {
        case "portrait": XCUIDevice.shared.orientation = .portrait
        case "landscapeLeft": XCUIDevice.shared.orientation = .landscapeLeft
        default: break
        }
    }

    private func assertGalleryControlsHidden(in app: XCUIApplication) {
        XCTAssertFalse(app.staticTexts["Gallery Position"].exists)
        XCTAssertFalse(app.buttons["Gallery Image Search"].exists)
    }

    private func assertImageSearchProviders(in app: XCUIApplication) {
        for provider in ["Google Lens", "Yandex", "TinEye", "SauceNAO", "IQDB", "trace.moe"] {
            XCTAssertTrue(app.buttons["Image Search \(provider)"].isHittable)
        }
    }

    func testArchivedGeneralFindsNewerThread() {
        let app = launchThreadFixture(extraArguments: ["--ui-general-rollover"])
        openFixtureThread(in: app)
        app.buttons["Follow This General"].tap()
        app.buttons["Save General"].tap()
        app.buttons["Find Next General"].tap()
        app.buttons["Precious Metals General"].tap()
        XCTAssertTrue(app.staticTexts["#200"].waitForExistence(timeout: 10))
        attachScreenshot("Next General")
    }

    func testBoardFilterHidesMatchingPostInClassicCompactTheme() {
        let app = launchThreadFixture(rememberProgress: false, extraArguments: ["-chanTheme", "Yotsuba B", "-compactPosts", "YES"])
        app.buttons["Settings"].tap()
        app.buttons["Filters & Highlights"].tap()
        app.textFields["Filter Board"].tap()
        app.textFields["Filter Board"].typeText("biz")
        app.textFields["Filter Pattern"].tap()
        app.textFields["Filter Pattern"].typeText("Reply 100.")
        app.buttons["Add Filter"].tap()
        app.buttons["Boards"].tap()
        openFixtureThread(in: app)
        XCTAssertTrue(app.staticTexts["#101"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["#100"].exists)
        attachScreenshot("Yotsuba B Compact Filtered Thread")
    }

    func testReplyDraftQuotesPostAndWatcherChecksSavedThread() {
        let app = launchThreadFixture(seedProgress: true)
        openFixtureThread(in: app, anchor: "#p105")
        app.buttons["Toggle Thread Favorite"].tap()
        app.buttons["Post Options 105"].tap()
        app.buttons["Draft Reply To Post"].tap()
        let draft = app.textViews["Reply Draft"]
        XCTAssertTrue(draft.waitForExistence(timeout: 5))
        XCTAssertTrue((draft.value as? String ?? "").contains(">>105"))
        attachScreenshot("Quoted Reply Draft")
        app.buttons["Done"].tap()
        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.buttons["Favorites"].tap()
        app.buttons["Thread Watcher"].tap()
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "unread")).firstMatch.waitForExistence(timeout: 5))
        attachScreenshot("Thread Watcher")
    }

    func testRecentThreadsResumePositionAndCanBeCleared() {
        let app = launchThreadFixture()
        openFixtureThread(in: app, anchor: "#p105")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.buttons["Recent Threads"].tap()
        let recent = app.buttons["Recent Thread biz/100"]
        XCTAssertTrue(recent.waitForExistence(timeout: 5))
        attachScreenshot("Recent Threads")
        recent.tap()
        XCTAssertTrue(app.staticTexts["#105"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["#105"].isHittable)
        XCTAssertFalse(app.staticTexts["#100"].isHittable)
        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.buttons["Clear Recent Threads"].tap()
        app.buttons["Clear All"].tap()
        XCTAssertTrue(app.staticTexts["No Recent Threads"].waitForExistence(timeout: 5))
    }

    func testRecentThreadsDoNotCollectWhenRememberingIsDisabled() {
        let app = launchThreadFixture(rememberProgress: false)
        openFixtureThread(in: app)
        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.buttons["Recent Threads"].tap()
        XCTAssertTrue(app.staticTexts["No Recent Threads"].waitForExistence(timeout: 5))
    }

    func testSaveReplyAndReopenExactPostFromFavorites() {
        let app = launchThreadFixture(rememberProgress: false)
        openFixtureThread(in: app, anchor: "#p105")
        app.buttons["Post Options 105"].tap()
        app.buttons["Save Selected Reply"].tap()
        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.buttons["Favorites"].tap()
        app.buttons["Saved Replies"].tap()
        XCTAssertTrue(app.staticTexts["/biz/ · #105"].waitForExistence(timeout: 5))
        attachScreenshot("Saved Reply Text")
        app.buttons["Open Saved Reply 105"].tap()
        XCTAssertTrue(app.staticTexts["#105"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["#105"].isHittable)
        XCTAssertFalse(app.staticTexts["#100"].isHittable)
        app.buttons["Post Options 105"].tap()
        XCTAssertEqual(app.buttons["Save Selected Reply"].label, "Remove Saved Reply")
        app.buttons["Save Selected Reply"].tap()
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.staticTexts["No Saved Replies"].waitForExistence(timeout: 5))
    }

    func testJumpBetweenFirstPostAndLatestReply() {
        let app = launchThreadFixture(rememberProgress: false)
        openFixtureThread(in: app)
        XCTAssertTrue(app.staticTexts["#100"].isHittable)
        app.buttons["Thread Jump Menu"].tap()
        app.buttons["Jump To Latest Reply"].tap()
        XCTAssertTrue(app.staticTexts["#114"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["#114"].isHittable)
        XCTAssertFalse(app.staticTexts["#100"].isHittable)
        attachScreenshot("Jump To Latest Reply")
        app.buttons["Post Options 114"].tap()
        app.buttons["Hide Selected Post"].tap()
        XCTAssertTrue(app.buttons["Undo Hide"].waitForExistence(timeout: 5))
        app.buttons["Thread Jump Menu"].tap()
        app.buttons["Jump To First Post"].tap()
        XCTAssertTrue(app.staticTexts["#100"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["#100"].isHittable)
        XCTAssertFalse(app.staticTexts["#114"].isHittable)
        app.buttons["Thread Jump Menu"].tap()
        app.buttons["Jump To Latest Reply"].tap()
        XCTAssertTrue(app.staticTexts["#113"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["#113"].isHittable)
        XCTAssertFalse(app.staticTexts["#114"].exists)
    }

    func testFavoritesBackupShowsSavedGeneralAndOpensExport() {
        let app = launchApp()
        app.buttons["Settings"].tap()
        app.buttons["Manage Favorites Backup"].tap()
        XCTAssertTrue(app.buttons["Export Favorites"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Export Favorites"].isEnabled)
        XCTAssertTrue(app.buttons["Import Favorites"].isEnabled)
        app.buttons["Favorites"].tap()
        app.buttons["Follow General Button"].tap()
        fillGeneral(in: app, name: "Precious Metals General")
        app.buttons["Save General"].tap()
        app.buttons["Settings"].tap()
        XCTAssertTrue(app.buttons["Export Favorites"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Export Favorites"].isEnabled)
        attachScreenshot("Favorites Backup")
        app.buttons["Export Favorites"].tap()
        // Files exposes different export controls at Browse and within a folder.
        // Require the actual save picker and verify its filename when exposed.
        // A cold hosted simulator can take over 30 seconds to initialize Files.
        XCTAssertTrue(app.otherElements["Browse View (Picker)"].firstMatch.waitForExistence(timeout: 60))
        let filename = app.textFields["DOCPicker.filenameTextField"]
        let ready = NSPredicate { _, _ in filename.exists || app.buttons["Save"].exists }
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: ready, object: nil)], timeout: 20), .completed)
        if filename.exists {
            XCTAssertTrue(["Swiftchan Favorites", "Swiftchan Favorites.json"].contains(filename.value as? String ?? ""))
        }
        attachScreenshot("Export Favorites In Files")
    }

    func testFollowNamedGeneralDirectlyFromFavoritesAndEditIt() {
        let app = launchApp()
        app.buttons["Favorites"].tap()
        app.buttons["Follow General Button"].tap()
        fillGeneral(in: app, name: "Precious Metals General")
        attachScreenshot("Follow Precious Metals General")
        app.buttons["Save General"].tap()
        XCTAssertTrue(app.staticTexts["Precious Metals General"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["/biz/ · /pmg/"].exists)

        // Following it again updates the existing entry instead of duplicating it.
        app.buttons["Follow General Button"].tap()
        fillGeneral(in: app, name: "Metals Watch")
        app.buttons["Save General"].tap()
        XCTAssertTrue(app.staticTexts["Metals Watch"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["Precious Metals General"].exists)
        XCTAssertEqual(app.staticTexts.matching(identifier: "/biz/ · /pmg/").count, 1)
        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Metals Watch")).firstMatch
        row.swipeRight()
        app.buttons["Edit"].tap()
        XCTAssertTrue(app.navigationBars["Edit General"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.textFields["General Board"].value as? String, "biz")
        XCTAssertEqual(app.textFields["General Tag"].value as? String, "/pmg/")
        XCTAssertEqual(nameField(in: app).value as? String, "Metals Watch")
        let name = nameField(in: app)
        name.tap()
        // A literal marker avoids autocorrection and does not assume cursor placement.
        name.typeText("12345")
        let edited = NSPredicate(format: "value CONTAINS %@", "12345")
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: edited, object: name)], timeout: 10), .completed)
        let editedName = name.value as? String ?? ""
        XCTAssertTrue(editedName.contains("12345"))
        XCTAssertNotEqual(editedName, "Metals Watch")
        app.buttons["Save General"].tap()
        XCTAssertTrue(app.staticTexts[editedName].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts.matching(identifier: "/biz/ · /pmg/").count, 1)
        attachScreenshot("Followed General")
    }

    func testOpenLinkRejectsUnrelatedURLWithoutNavigating() {
        let app = launchApp()
        XCTAssertTrue(app.buttons["Open Link Button"].waitForExistence(timeout: 5))
        app.buttons["Open Link Button"].tap()
        let field = app.textFields["Open Link URL"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("https://example.com")
        app.buttons["Open Link Confirm"].tap()
        XCTAssertTrue(app.staticTexts["Open Link Error"].waitForExistence(timeout: 5))
        attachScreenshot("Invalid Link Feedback")
        app.buttons["Cancel"].tap()
        XCTAssertTrue(app.buttons["Open Link Button"].waitForExistence(timeout: 5))
    }

    func testFollowGeneralFromThreadPrefillsFieldsAndPreservesCustomName() {
        let app = launchThreadFixture()
        openFixtureThread(in: app)
        app.buttons["Follow This General"].tap()
        XCTAssertEqual(app.textFields["General Board"].value as? String, "biz")
        XCTAssertEqual(app.textFields["General Tag"].value as? String, "/pmg/")
        XCTAssertEqual(nameField(in: app).value as? String, "Precious Metals General")
        let name = nameField(in: app)
        name.tap()
        name.typeText("My ")
        let customName = name.value as? String ?? ""
        XCTAssertTrue(customName.contains("My "))
        attachScreenshot("Follow From Thread")
        app.buttons["Save General"].tap()
        app.buttons["Follow This General"].tap()
        XCTAssertTrue(app.navigationBars["Edit General"].waitForExistence(timeout: 5))
        XCTAssertEqual(nameField(in: app).value as? String, customName)
        app.buttons["Cancel"].tap()
        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.buttons["Favorites"].tap()
        XCTAssertTrue(app.staticTexts[customName].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts.matching(identifier: "/biz/ · /pmg/").count, 1)
    }

    func testResumeUnreadJumpAndSavePositionOnReopeningThread() {
        let app = launchThreadFixture(seedProgress: true)
        openFixtureThread(in: app)
        let savedPost = app.staticTexts["#105"]
        XCTAssertTrue(savedPost.waitForExistence(timeout: 5))
        XCTAssertTrue(savedPost.isHittable)
        XCTAssertFalse(app.staticTexts["#100"].isHittable)
        XCTAssertFalse(app.buttons["Jump To Unread"].exists)
        app.buttons["Thread Jump Menu"].tap()
        let jump = app.buttons["Jump To Unread"]
        XCTAssertTrue(jump.waitForExistence(timeout: 5))
        attachScreenshot("Restored Position And Unread Replies")
        jump.tap()
        let scroll = app.scrollViews["Thread Posts"]
        for _ in 0..<10 where !app.staticTexts["#114"].isHittable { scroll.swipeUp() }
        XCTAssertTrue(app.staticTexts["#114"].isHittable)
        app.navigationBars.buttons.element(boundBy: 0).tap()
        openFixtureThread(in: app)
        XCTAssertTrue(app.staticTexts["#114"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["#114"].isHittable)
        XCTAssertFalse(app.staticTexts["#100"].isHittable)
        XCTAssertFalse(app.buttons["Jump To Unread"].exists)
        attachScreenshot("Reopened At Saved Position")
    }

    func testPostLinkTakesPriorityOverRememberedPosition() {
        let app = launchThreadFixture(seedProgress: true)
        openFixtureThread(in: app, anchor: "#p112")
        XCTAssertTrue(app.staticTexts["#112"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["#112"].isHittable)
        XCTAssertFalse(app.staticTexts["#105"].isHittable)
    }

    func testRememberingCanBeDisabledWithoutRestoringOrShowingUnread() {
        let app = launchThreadFixture(seedProgress: true, rememberProgress: false)
        openFixtureThread(in: app)
        XCTAssertTrue(app.staticTexts["#100"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["#100"].isHittable)
        XCTAssertFalse(app.buttons["Jump To Unread"].exists)
    }

    func testHideReplyCanBeUndoneImmediately() {
        let app = launchThreadFixture()
        openFixtureThread(in: app, anchor: "#p105")
        app.buttons["Post Options 105"].tap()
        XCTAssertTrue(app.buttons["Hide Selected Post"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Share Selected Post"].isHittable)
        attachScreenshot("Post Sharing Options")
        app.buttons["Hide Selected Post"].tap()
        XCTAssertTrue(app.buttons["Undo Hide"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["#105"].exists)
        attachScreenshot("Hidden Reply With Undo")
        app.buttons["Undo Hide"].tap()
        XCTAssertTrue(app.staticTexts["#105"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Undo Hide"].exists)
    }

    func testHiddenThreadCanBeRestoredFromSettings() {
        let app = launchThreadFixture()
        openFixtureThread(in: app)
        app.buttons["Post Options 100"].tap()
        XCTAssertTrue(app.buttons["Hide Selected Post"].waitForExistence(timeout: 5))
        app.buttons["Hide Selected Post"].tap()
        XCTAssertTrue(app.buttons["Undo Hide"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["#100"].exists)
        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.buttons["Settings"].tap()
        app.buttons["Manage Hidden Posts"].tap()
        let restore = app.buttons["Restore Hidden biz/100"]
        XCTAssertTrue(restore.waitForExistence(timeout: 5))
        attachScreenshot("Manage Hidden Threads")
        restore.tap()
        XCTAssertTrue(app.staticTexts["Nothing Hidden"].waitForExistence(timeout: 5))
        app.buttons["Boards"].tap()
        openFixtureThread(in: app, anchor: "#p100")
        XCTAssertTrue(app.staticTexts["#100"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["#100"].isHittable)
    }

    /// The Santa hat hangs over neighboring cards and thumbnails, so from Dec 24 to 26 it changes
    /// frames and hittability. These checks are about layout and must not depend on the calendar.
    private static let seasonalEffectsOff = ["-seasonalEffects", "NO"]

    private func launchThreadFixture(seedProgress: Bool = false, rememberProgress: Bool = true, extraArguments: [String] = []) -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "--ui-thread-fixture", "-biometricsEnabled", "NO", "-rememberThreadPositions", rememberProgress ? "YES" : "NO"] + Self.seasonalEffectsOff
        if seedProgress { app.launchArguments.append("--ui-reading-seed") }
        app.launchArguments += extraArguments
        app.launch()
        return app
    }

    private func openFixtureThread(in app: XCUIApplication, anchor: String = "") {
        XCTAssertTrue(app.buttons["Open Link Button"].waitForExistence(timeout: 5))
        app.buttons["Open Link Button"].tap()
        let field = app.textFields["Open Link URL"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("https://boards.4chan.org/biz/thread/100" + anchor)
        app.buttons["Open Link Confirm"].tap()
        XCTAssertTrue(app.buttons["Follow This General"].waitForExistence(timeout: 5))
    }

    private func launchApp() -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "-biometricsEnabled", "NO"] + Self.seasonalEffectsOff
        app.launch()
        return app
    }

    private func fillGeneral(in app: XCUIApplication, name: String) {
        let board = app.textFields["General Board"]
        XCTAssertTrue(board.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Save General"].isEnabled)
        board.tap()
        board.typeText("/biz/")
        app.textFields["General Tag"].tap()
        app.textFields["General Tag"].typeText("/pmg/")
        nameField(in: app).tap()
        nameField(in: app).typeText(name)
        let completeName = NSPredicate(format: "value == %@", name)
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: completeName, object: nameField(in: app))], timeout: 20), .completed)
        XCTAssertTrue(app.buttons["Save General"].isEnabled)
    }

    private func nameField(in app: XCUIApplication) -> XCUIElement {
        let field = app.textFields["General Name"]
        return field.exists ? field : app.textViews["General Name"]
    }

    private func attachScreenshot(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
