//
//  GalleryMediaBox.swift
//  swiftchan
//

import SwiftUI

/// Where a gallery page puts its media on a display that hardware partly covers.
///
/// A closed iPhone Duo keeps a strip beside its outer camera out of the safe area. The gallery
/// shows no bars there, so media uses the strip whenever that makes it larger without putting
/// part of it under the camera.
enum GalleryMediaBox {
    /// The rectangle to fit the media in.
    ///
    /// - Parameters:
    ///   - bounds: The whole page, including any strip outside the safe area.
    ///   - safeArea: The part of `bounds` inside the safe area.
    ///   - occlusions: The parts of `bounds` that hardware covers, or `nil` when unknown.
    ///   - aspectRatio: Width over height of the media, or `nil` when the post does not say.
    static func frame(in bounds: CGRect, safeArea: CGRect, occlusions: [CGRect]?, aspectRatio: CGFloat?) -> CGRect {
        guard bounds != safeArea else { return bounds }
        // Without both, nothing says what a larger box would put under the camera.
        guard let occlusions, let aspectRatio, aspectRatio > 0, aspectRatio.isFinite else { return safeArea }

        if isClear(fitted(aspectRatio, in: bounds), of: occlusions) { return bounds }

        let band = clearBand(of: bounds, occlusions: occlusions)
        guard band.height > 0, isClear(fitted(aspectRatio, in: band), of: occlusions) else { return safeArea }
        return area(fitted(aspectRatio, in: band)) > area(fitted(aspectRatio, in: safeArea)) ? band : safeArea
    }

    /// The media's own rectangle once it is scaled to fit `box` and centered in it.
    static func fitted(_ aspectRatio: CGFloat, in box: CGRect) -> CGRect {
        guard box.width > 0, box.height > 0 else { return CGRect(origin: box.origin, size: .zero) }
        let width = min(box.width, box.height * aspectRatio)
        let height = width / aspectRatio
        return CGRect(x: box.midX - width / 2, y: box.midY - height / 2, width: width, height: height)
    }

    /// The full-width part of `bounds` between the occlusions at its top and at its bottom.
    private static func clearBand(of bounds: CGRect, occlusions: [CGRect]) -> CGRect {
        var top = bounds.minY
        var bottom = bounds.maxY
        for occlusion in occlusions where occlusion.intersects(bounds) {
            if occlusion.midY < bounds.midY {
                top = max(top, occlusion.maxY)
            } else {
                bottom = min(bottom, occlusion.minY)
            }
        }
        return CGRect(x: bounds.minX, y: top, width: bounds.width, height: max(0, bottom - top))
    }

    /// How far `box` reaches past `safeArea` on each side, by the display's own left and right.
    static func overhang(of box: CGRect, past safeArea: CGRect) -> UIEdgeInsets {
        UIEdgeInsets(top: max(0, safeArea.minY - box.minY), left: max(0, safeArea.minX - box.minX),
                     bottom: max(0, box.maxY - safeArea.maxY), right: max(0, box.maxX - safeArea.maxX))
    }

    private static func isClear(_ rect: CGRect, of occlusions: [CGRect]) -> Bool {
        !occlusions.contains { $0.intersects(rect) }
    }

    private static func area(_ rect: CGRect) -> CGFloat { rect.width * rect.height }
}

/// The display around the gallery's pages, measured by the gallery.
///
/// Each page lives in its own hosting controller. It does not share the gallery's safe area,
/// and its own frame moves across the display while it is swiped, so a page reads the pager's
/// resting geometry from here. Observable, because that is the only change a page sees.
@Observable
final class GalleryPageGeometry {
    /// The pager's frame, in global coordinates.
    var pager = CGRect.zero
    /// The gallery's safe area, in global coordinates.
    var safeArea = CGRect.zero
    /// What hardware covers, in the pager's coordinates; `nil` when the system does not say.
    var occlusions: [CGRect]?

    /// The part of a page to fit media of this shape in, in the page's coordinates. `nil` when
    /// the media simply fills the page, which is every page on a display with nothing to avoid.
    func mediaBox(aspectRatio: CGFloat?) -> CGRect? {
        guard !pager.isEmpty, !safeArea.isEmpty else { return nil }
        let bounds = CGRect(origin: .zero, size: pager.size)
        let safeArea = safeArea.offsetBy(dx: -pager.minX, dy: -pager.minY).intersection(bounds)
        let box = GalleryMediaBox.frame(in: bounds, safeArea: safeArea, occlusions: occlusions, aspectRatio: aspectRatio)
        return box == bounds ? nil : box
    }

    /// How far a page's media reaches past the safe area on each side. Only the picture uses that
    /// space: controls drawn over the media, such as a video's transport bar, stay this far in.
    func mediaOverhang(aspectRatio: CGFloat?) -> UIEdgeInsets {
        guard !pager.isEmpty, !safeArea.isEmpty else { return .zero }
        let bounds = CGRect(origin: .zero, size: pager.size)
        let safeArea = safeArea.offsetBy(dx: -pager.minX, dy: -pager.minY).intersection(bounds)
        return GalleryMediaBox.overhang(of: mediaBox(aspectRatio: aspectRatio) ?? bounds, past: safeArea)
    }
}

extension EnvironmentValues {
    /// How far controls drawn over a gallery page's media stay in from its edges, so they keep to
    /// the safe area while the picture reaches past it. Zero wherever the media is inside the safe area.
    @Entry var mediaControlInsets = EdgeInsets()
}

extension View {
    /// Fits a gallery page's media into the box `GalleryMediaBox` gives it.
    func galleryMediaBox(aspectRatio: CGFloat?, in page: GalleryPageGeometry) -> some View {
        modifier(GalleryMediaBoxLayout(aspectRatio: aspectRatio, page: page))
    }

    /// Reports the frame and covered parts of the gallery's pager to `page`.
    func measuringGalleryPager(into page: GalleryPageGeometry) -> some View {
        onGeometryChange(for: GalleryPagerMeasure.self) { geometry in
            GalleryPagerMeasure(frame: geometry.frame(in: .global), occlusions: geometry.occlusions)
        } action: { measure in
            page.pager = measure.frame
            page.occlusions = measure.occlusions
            debugPrint("🖼️ gallery pager=\(measure.frame) occlusions=\(measure.occlusions.map { "\($0)" } ?? "unknown")")
        }
    }

    /// Lets full-screen content that shows no bars reach under the strip where iPhone Duo keeps
    /// its vertical system bar. Does nothing on other devices.
    @ViewBuilder
    func reachingUnderVerticalBar() -> some View {
#if IPHONE_DUO_LAYOUTS
        if #available(iOS 27.1, *) {
            modifier(VerticalBarReach())
        } else {
            self
        }
#else
        self
#endif
    }
}

private struct GalleryPagerMeasure: Equatable {
    let frame: CGRect
    let occlusions: [CGRect]?
}

private extension GeometryProxy {
    /// The parts of this view that hardware such as a camera covers, where the system reports them.
    var occlusions: [CGRect]? {
#if IPHONE_DUO_LAYOUTS
        if #available(iOS 27.1, *) {
            // Fixed, because these are compared with frames in global coordinates, which do not
            // flip for right-to-left languages.
            return reservedRegions(kind: .occlusion, layoutDirectionBehavior: .fixed).map(\.frame)
        }
#endif
        return nil
    }
}

private struct GalleryMediaBoxLayout: ViewModifier {
    let aspectRatio: CGFloat?
    let page: GalleryPageGeometry
    @Environment(\.layoutDirection) private var layoutDirection

    func body(content: Content) -> some View {
        let box = page.mediaBox(aspectRatio: aspectRatio)
        let overhang = page.mediaOverhang(aspectRatio: aspectRatio)
        let rightToLeft = layoutDirection == .rightToLeft
        content
            .environment(\.mediaControlInsets,
                         EdgeInsets(top: overhang.top, leading: rightToLeft ? overhang.right : overhang.left,
                                    bottom: overhang.bottom, trailing: rightToLeft ? overhang.left : overhang.right))
            .frame(width: box?.width, height: box?.height)
            .offset(x: box.map { $0.midX - page.pager.width / 2 } ?? 0,
                    y: box.map { $0.midY - page.pager.height / 2 } ?? 0)
    }
}

#if IPHONE_DUO_LAYOUTS
@available(iOS 27.1, *)
private struct VerticalBarReach: ViewModifier {
    @Environment(\.toolbarVerticalEdge) private var verticalBarEdge

    func body(content: Content) -> some View {
        content.ignoresSafeArea(.container, edges: edges)
    }

    private var edges: Edge.Set {
        switch verticalBarEdge {
        case .some(.leading): .leading
        case .some(.trailing): .trailing
        case .none: []
        }
    }
}
#endif
