//
//  FoldLayoutTests.swift
//  swiftchanTests
//

import XCTest
@testable import swiftchan

final class FoldLayoutTests: XCTestCase {
    func testAnOpenDuoShowsFourCatalogCardsInsteadOfSix() {
        // 951 pt display less the 84 pt vertical bar.
        XCTAssertEqual(FoldLayout.catalogColumnCount(width: 867, unfolds: true), 4)
        XCTAssertEqual(FoldLayout.catalogColumnCount(width: 867, unfolds: false), 6)
    }

    func testCatalogColumnsOnOtherDevicesAreUnchanged() {
        XCTAssertEqual(FoldLayout.catalogColumnCount(width: 820, unfolds: false), 5, "iPad portrait")
        XCTAssertEqual(FoldLayout.catalogColumnCount(width: 1366, unfolds: false), 9, "iPad Pro landscape")
        XCTAssertEqual(FoldLayout.catalogColumnCount(width: 402, unfolds: false), 2, "iPhone portrait")
    }

    func testCatalogNeverDropsBelowTwoColumns() {
        XCTAssertEqual(FoldLayout.catalogColumnCount(width: 300, unfolds: true), 2)
        XCTAssertEqual(FoldLayout.catalogColumnCount(width: 0, unfolds: true), 2)
        XCTAssertEqual(FoldLayout.catalogColumnCount(width: .infinity, unfolds: false), 2)
        XCTAssertEqual(FoldLayout.catalogColumnCount(width: .nan, unfolds: false), 2)
    }

    func testBoardsPairUpOnlyOnAWideUnfoldedDisplay() {
        XCTAssertEqual(FoldLayout.boardColumnCount(width: 867, unfolds: true, accessibilityTextSize: false), 2, "open Duo")
        XCTAssertEqual(FoldLayout.boardColumnCount(width: 585, unfolds: true, accessibilityTextSize: false), 1, "Tabletop")
        XCTAssertEqual(FoldLayout.boardColumnCount(width: 867, unfolds: true, accessibilityTextSize: true), 1)
        XCTAssertEqual(FoldLayout.boardColumnCount(width: 382, unfolds: false, accessibilityTextSize: false), 1, "closed Duo")
        XCTAssertEqual(FoldLayout.boardColumnCount(width: 1366, unfolds: false, accessibilityTextSize: false), 1, "iPad")
        XCTAssertEqual(FoldLayout.boardColumnCount(width: .nan, unfolds: true, accessibilityTextSize: false), 1)
    }

    func testSidesOfABentVerticalFold() {
        // The book pose measured in docs/iphone-duo-testing.md.
        let fold = CGRect(x: 455.5, y: 0, width: 40, height: 669)
        let sides = FoldLayout.sides(of: fold, leadingMargin: 20, trailingMargin: 20, in: 867)
        XCTAssertEqual(sides, FoldLayout.Sides(leadingWidth: 435.5, gap: 80))
    }

    func testAHorizontalOrOutsideFoldHasNoSides() {
        let tabletop = CGRect(x: 0, y: 455.5, width: 669, height: 40)
        XCTAssertNil(FoldLayout.sides(of: tabletop, leadingMargin: 20, trailingMargin: 20, in: 669))
        let atTheEdge = CGRect(x: 0, y: 0, width: 40, height: 669)
        XCTAssertNil(FoldLayout.sides(of: atTheEdge, leadingMargin: 20, trailingMargin: 20, in: 867))
        let pastTheEnd = CGRect(x: 850, y: 0, width: 40, height: 669)
        XCTAssertNil(FoldLayout.sides(of: pastTheEnd, leadingMargin: 20, trailingMargin: 20, in: 867))
    }

    func testAFoldThatLeavesNoRoomForACardHasNoSides() {
        // The same book pose reported to a screen sliding out under a push, either direction.
        let slidLeft = CGRect(x: 740.5, y: 0, width: 40, height: 669)
        XCTAssertNil(FoldLayout.sides(of: slidLeft, leadingMargin: 20, trailingMargin: 20, in: 867))
        let slidRight = CGRect(x: 170.5, y: 0, width: 40, height: 669)
        XCTAssertNil(FoldLayout.sides(of: slidRight, leadingMargin: 20, trailingMargin: 20, in: 867))
        // The vertical bar on the leading edge instead: both sides still hold a column.
        let barLeading = CGRect(x: 371.5, y: 0, width: 40, height: 669)
        XCTAssertEqual(
            FoldLayout.sides(of: barLeading, leadingMargin: 20, trailingMargin: 20, in: 867),
            FoldLayout.Sides(leadingWidth: 351.5, gap: 80)
        )
    }

    func testAScreenSlidingOutKeepsItsSides() {
        let memory = FoldLayout.Memory()
        let book = FoldLayout.Pose(unfolds: true, isFolded: true, sides: FoldLayout.Sides(leadingWidth: 435.5, gap: 80))
        _ = memory.pose(live: book, width: 867)
        let sliding = FoldLayout.Pose(unfolds: true, isFolded: true, sides: nil)
        XCTAssertEqual(memory.pose(live: sliding, width: 867), book)
        XCTAssertEqual(memory.pose(live: FoldLayout.Pose(), width: 867), book, "then covered")

        let tabletop = FoldLayout.Pose(unfolds: true, isFolded: true, sides: nil)
        XCTAssertEqual(memory.pose(live: tabletop, width: 585), tabletop, "another width is another pose")
    }

    func testACoveredScreenKeepsThePoseItLastSaw() {
        let memory = FoldLayout.Memory()
        let book = FoldLayout.Pose(unfolds: true, isFolded: true, sides: FoldLayout.Sides(leadingWidth: 435.5, gap: 80))
        XCTAssertEqual(memory.pose(live: book, width: 867), book)
        XCTAssertEqual(memory.pose(live: FoldLayout.Pose(), width: 867), book, "covered: the system reports no fold")

        let flat = FoldLayout.Pose(unfolds: true)
        XCTAssertEqual(memory.pose(live: flat, width: 867), flat, "a live report replaces the remembered one")
        XCTAssertEqual(memory.pose(live: FoldLayout.Pose(), width: 867), flat)
    }

    func testTheClosedDisplayGetsNoRememberedPose() {
        let memory = FoldLayout.Memory()
        XCTAssertEqual(memory.pose(live: FoldLayout.Pose(), width: 867), FoldLayout.Pose(), "nothing seen yet")
        _ = memory.pose(live: FoldLayout.Pose(unfolds: true), width: 867)
        XCTAssertEqual(memory.pose(live: FoldLayout.Pose(), width: 382), FoldLayout.Pose())
    }

    func testPairsKeepOrderAndLeaveAnOddItemAlone() {
        XCTAssertEqual(FoldLayout.pairs([1, 2, 3, 4, 5]), [[1, 2], [3, 4], [5]])
        XCTAssertEqual(FoldLayout.pairs([1]), [[1]])
        XCTAssertEqual(FoldLayout.pairs([Int]()), [])
    }
}
