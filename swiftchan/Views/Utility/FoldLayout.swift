//
//  FoldLayout.swift
//  swiftchan
//

import SwiftUI

/// Column arithmetic for the screens that lay out differently on a display that unfolds:
/// the catalog's card grid and the boards list.
enum FoldLayout {
    /// The narrowest a catalog card gets before the grid drops a column.
    static let minimumCardWidth: CGFloat = 140

    /// The same limit on a display that unfolds.
    ///
    /// An open iPhone Duo is held like a phone, not propped up like an iPad. At 140 pt it showed
    /// six cards of 144 pt, each narrower than a card on its own closed display (191 pt), and a
    /// comment wrapped two words to a line.
    static let minimumUnfoldedCardWidth: CGFloat = 200

    /// The narrowest a board row gets before the boards list goes back to one column.
    static let minimumBoardColumnWidth: CGFloat = 340

    /// How many cards the catalog puts in a row when nothing forces two.
    static func catalogColumnCount(width: CGFloat, unfolds: Bool) -> Int {
        guard width.isFinite, width > 0 else { return 2 }
        return max(2, Int(width / (unfolds ? minimumUnfoldedCardWidth : minimumCardWidth)))
    }

    /// How many board rows sit side by side: two on an unfolded display that is wide enough.
    ///
    /// Everything else keeps the one list, including Tabletop (too narrow) and the accessibility
    /// text sizes, where half the width holds too few words of a description.
    static func boardColumnCount(width: CGFloat, unfolds: Bool, accessibilityTextSize: Bool) -> Int {
        guard unfolds, !accessibilityTextSize, width.isFinite else { return 1 }
        return width >= minimumBoardColumnWidth * 2 ? 2 : 1
    }

    /// The usable width before a vertical fold and the distance to skip across it.
    struct Sides: Equatable {
        let leadingWidth: CGFloat
        let gap: CGFloat
    }

    /// The sides of a fold, or `nil` when the fold is horizontal, not strictly inside the width,
    /// or leaves a side too narrow for one card.
    ///
    /// The narrow case is a screen in transit: while a pushed screen covers it, the system slides
    /// it about 285 pt sideways and reports the fold where it then falls (measured on the
    /// iOS 27.2 simulator: a 720.5 pt side and a 66.5 pt side, against 435.5 and 351.5 at rest).
    ///
    /// - Parameters:
    ///   - fold: The fold's frame in the container's coordinates.
    ///   - leadingMargin: Extra space to keep clear before the fold.
    ///   - trailingMargin: Extra space to keep clear after the fold.
    ///   - width: The container's width.
    static func sides(of fold: CGRect, leadingMargin: CGFloat, trailingMargin: CGFloat, in width: CGFloat) -> Sides? {
        guard fold.height > fold.width, fold.minX > 0, fold.maxX < width else { return nil }
        let sides = Sides(leadingWidth: max(0, fold.minX - leadingMargin), gap: fold.width + leadingMargin + trailingMargin)
        let trailingWidth = width - sides.leadingWidth - sides.gap
        guard min(sides.leadingWidth, trailingWidth) >= minimumUnfoldedCardWidth else { return nil }
        return sides
    }

    /// Groups items into rows of two, the last row holding one when the count is odd.
    static func pairs<Item>(_ items: [Item]) -> [[Item]] {
        stride(from: 0, to: items.count, by: 2).map { Array(items[$0..<min($0 + 2, items.count)]) }
    }
}

extension FoldLayout {
    /// What a container knows about the fold in its display.
    struct Pose: Equatable {
        /// The display has a fold, bent or flat.
        var unfolds = false
        /// The display is bent at its fold right now.
        var isFolded = false
        /// The two sides of a bent vertical fold inside the container.
        var sides: Sides?
    }

    /// Carries a screen's fold pose over the time it spends covered.
    ///
    /// The system reports no fold to a screen that another screen covers (measured on the
    /// iOS 27.2 simulator: the catalog under a pushed thread). Laying out for that would drop a
    /// covered catalog from four columns to six and back, and a grid that changes height while
    /// it is covered loses its scroll position. A container as wide as the one that last saw a
    /// fold is still on the unfolded display, so it keeps that pose; the closed display is
    /// narrower and gets none.
    final class Memory {
        private var seen: (width: CGFloat, pose: Pose)?

        func pose(live: Pose, width: CGFloat) -> Pose {
            if live.unfolds {
                // Bent with no usable sides, where this width had them: the screen is sliding
                // out under a push. The hinge has not moved, so the sides it had still hold.
                if live.isFolded, live.sides == nil, let seen, seen.width == width, seen.pose.isFolded, seen.pose.sides != nil {
                    return seen.pose
                }
                seen = (width, live)
                return live
            }
            if let seen, seen.width == width { return seen.pose }
            return live
        }
    }
}

extension GeometryProxy {
    /// The fold as the system reports it to this container right now. A covered screen gets
    /// none, so lay out from `FoldLayout.Memory.pose(live:width:)` instead of from this.
    var foldPose: FoldLayout.Pose {
#if IPHONE_DUO_LAYOUTS
        if #available(iOS 27.1, *) {
            let bent = reservedRegions(kind: .division)
            // The system controls can make the two sides different widths.
            let sides = bent.lazy.compactMap {
                FoldLayout.sides(
                    of: $0.frame,
                    leadingMargin: $0.margins.leading,
                    trailingMargin: $0.margins.trailing,
                    in: size.width
                )
            }.first
            return FoldLayout.Pose(
                unfolds: !reservedRegions(kind: .division, options: .includeInactive).isEmpty,
                isFolded: !bent.isEmpty,
                sides: sides
            )
        }
#endif
        return FoldLayout.Pose()
    }
}
