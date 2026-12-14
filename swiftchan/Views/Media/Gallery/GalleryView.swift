//
//  GalleryView.swift
//  swiftchan
//
//  Created on 11/5/20.
//

import SwiftUI
import UIKit

struct GalleryView: View {
    @AppStorage("showGalleryPreview") var showGalleryPreview = false

    @Environment(AppState.self) private var appState
    @Environment(ThreadViewModel.self) private var viewModel
    @Environment(PresentationState.self) private var state

    let index: Int

    @State private var selection: Int
    @State private var canPage = true
    @State private var showControls = false
    @State private var canShowContextMenu = true
    @State private var isSeeking = false
    @State private var isZoomed = false
    @State private var pagerScrollView: UIScrollView?
    @State private var pageGeometry = GalleryPageGeometry()

    var onMediaChanged: ((Bool) -> Void)?
    var onPageDragChanged: ((CGFloat) -> Void)?

    init(index: Int) {
        self.index = index
        _selection = State(initialValue: index)
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            gallerySurface
        }
        .onDisappear {
            restorePagerScrolling()
        }
        // Block the zoom transition's pan-to-dismiss while pinch-zoomed into
        // media or scrubbing video, so those gestures keep priority.
        .interactiveDismissDisabled(isZoomed || isSeeking)
        .statusBar(hidden: true)
    }

    private var gallerySurface: some View {
        ZStack {
            galleryPager
                .simultaneousGesture(galleryControlsTap())
            galleryChrome
        }
    }

    private var canShowControls: Bool { !isZoomed && !isSeeking }

    private var showPreview: Bool { showControls && showGalleryPreview }

    private var galleryPager: some View {
        VerticalPagerView(
            selection: $selection,
            pageCount: viewModel.media.count,
            canScroll: canPage,
            onPageChanged: { index in
                updateActiveMedia(to: index)
            },
            onDragChanged: { translation in
                handlePagerDragChanged(translation)
            },
            onDragEnded: {
                handlePagerDragEnded()
            },
            onScrollViewCaptured: { scrollView in
                guard pagerScrollView !== scrollView else { return }
                DispatchQueue.main.async {
                    pagerScrollView = scrollView
                    scrollView.alwaysBounceVertical = true
                    scrollView.alwaysBounceHorizontal = false
                }
            },
            content: { pageIndex in
                mediaView(for: pageIndex)
            }
        )
        .measuringGalleryPager(into: pageGeometry)
        .reachingUnderVerticalBar()
        .onChange(of: state.galleryIndex) { _, newValue in
            guard selection != newValue,
                  viewModel.media.indices.contains(newValue) else { return }
            // Only move the pager here. Activation (and video playback) is
            // driven by onPageChanged, which fires when the transition ends.
            selection = newValue
        }
        .onChange(of: viewModel.media) { _, newMedia in
            guard newMedia.indices.contains(selection) else {
                let newIndex = max(0, min(selection, max(newMedia.count - 1, 0)))
                if newIndex != selection {
                    selection = newIndex
                }
                updateActiveMedia(to: newIndex)
                return
            }
        }
        .onAppear {
            let resolvedIndex: Int
            if viewModel.media.indices.contains(index) {
                resolvedIndex = index
            } else {
                resolvedIndex = max(0, min(index, max(viewModel.media.count - 1, 0)))
            }
            selection = resolvedIndex
            updateActiveMedia(to: resolvedIndex)
            isZoomed = false
            isSeeking = false
            refreshPagingState()
        }
    }

    private var galleryChrome: some View {
        @Bindable var state = state
        return ZStack {
            if showPreview {
                VStack {
                    Spacer()
                    GalleryPreviewView(selection: $state.galleryIndex)
                        .accessibilityIdentifier("Gallery Preview")
                        .transition(.opacity)
                        .padding(.bottom, 60)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onGeometryChange(for: CGRect.self) { geometry in
            geometry.frame(in: .global)
        } action: { safeArea in
            pageGeometry.safeArea = safeArea
            debugPrint("🖼️ gallery safeArea=\(safeArea)")
        }
        .overlay(alignment: .topLeading) { closeButton }
        .overlay(alignment: .topTrailing) {
            if showControls && canShowControls && viewModel.media.indices.contains(selection) {
                ReverseImageSearchMenu(media: viewModel.media[selection], identifier: "Gallery Image Search")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(12)
                    .background(.black.opacity(0.65), in: Capsule())
                    .padding(16)
            }
        }
        .overlay(alignment: .bottomTrailing) {
            if showControls && canShowControls && viewModel.media.indices.contains(selection) {
                Text("\(selection + 1) of \(viewModel.media.count)")
                    .font(.caption.monospacedDigit().weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(.black.opacity(0.65), in: Capsule())
                    .padding(16)
                    .padding(.bottom, positionBottomPadding)
                    .allowsHitTesting(false)
                    .accessibilityLabel("Media \(selection + 1) of \(viewModel.media.count)")
                    .accessibilityIdentifier("Gallery Position")
            }
        }
    }

    private var positionBottomPadding: CGFloat {
        if showPreview { return 100 }
        guard viewModel.media.indices.contains(selection) else { return 0 }
        return ReverseImageSearchProvider.usesThumbnail(for: viewModel.media[selection]) ? 80 : 0
    }

    private var closeButton: some View {
        Button {
            state.presentingGallery = false
        } label: {
            Image(systemName: "xmark.circle.fill")
                .font(.system(size: 28))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(.white)
                .shadow(radius: 4)
                .frame(width: 44, height: 44)
        }
        .padding(16)
        .opacity(isZoomed ? 0 : 1)
        .animation(.easeInOut(duration: 0.15), value: isZoomed)
        .accessibilityLabel("Close gallery")
        .accessibilityIdentifier(AccessibilityIdentifiers.galleryCloseButton)
    }

    @ViewBuilder
    private func mediaView(for index: Int) -> some View {
        if viewModel.media.indices.contains(index) {
            let media = viewModel.media[index]
            MediaView(media: media)
                .onMediaChanged { zoomed in
                    isZoomed = zoomed
                    refreshPagingState()
                    canShowContextMenu = !zoomed
                    if zoomed {
                        showControls = false
                    }
                    onMediaChanged?(zoomed)
                }
                .onSeekChanged { seeking in
                    isSeeking = seeking
                    refreshPagingState()
                    canShowContextMenu = !seeking
                    if seeking {
                        showControls = false
                    }
                }
                .mediaDownloadMenu(url: media.url, thumbnailURL: media.thumbnailUrl, canShowContextMenu: $canShowContextMenu)
                .accessibilityIdentifier(
                    AccessibilityIdentifiers.galleryMediaImage(media.index)
                )
                .galleryMediaBox(aspectRatio: media.aspectRatio, in: pageGeometry)
        } else {
            EmptyView()
        }
    }

    private func updateActiveMedia(to index: Int) {
        guard viewModel.media.indices.contains(index) else { return }

        onPageDragChanged?(.zero)
        canShowContextMenu = true
        showControls = false
        isZoomed = false
        isSeeking = false
        refreshPagingState()
        state.galleryIndex = index

        if index - 1 >= 0 {
            var previousItem = viewModel.media[index - 1]
            previousItem.isSelected = false
            viewModel.media[index - 1] = previousItem
        }

        if index + 1 < viewModel.media.count {
            var nextItem = viewModel.media[index + 1]
            nextItem.isSelected = false
            viewModel.media[index + 1] = nextItem
        }

        var currentItem = viewModel.media[index]
        currentItem.isSelected = true
        viewModel.media[index] = currentItem

        // Dynamic prefetching: update prefetch window as user swipes
        viewModel.prefetch(currentIndex: index)
    }

    private func galleryControlsTap() -> some Gesture {
        TapGesture()
            .onEnded {
                guard canShowControls else { return }
                withAnimation(.linear(duration: 0.2)) {
                    showControls.toggle()
                }
            }
    }

    private func handlePagerDragChanged(_ translation: CGFloat) {
        onPageDragChanged?(translation)
    }

    private func handlePagerDragEnded() {
        onPageDragChanged?(0)
    }

    private func refreshPagingState() {
        canPage = !isZoomed && !isSeeking
    }

    private func restorePagerScrolling() {
        if let scrollView = pagerScrollView {
            if scrollView.isScrollEnabled == false {
                scrollView.isScrollEnabled = true
            }
            scrollView.panGestureRecognizer.isEnabled = true
        }
        refreshPagingState()
    }

}

extension GalleryView: Buildable {
    func onMediaChanged(_ callback: ((Bool) -> Void)?) -> Self {
        mutating(keyPath: \.onMediaChanged, value: callback)
    }
    func onPageDragChanged(_ callback: ((CGFloat) -> Void)?) -> Self {
        mutating(keyPath: \.onPageDragChanged, value: callback)
    }
}

#if DEBUG
    #Preview {
        let viewModel = ThreadViewModel(boardName: "pol", id: 0)
        let urls = [
            URLExamples.image,
            URLExamples.gif,
            URLExamples.webm
        ]
        viewModel.setMedia(mediaUrls: urls, thumbnailMediaUrls: urls)

        return Group {
            GalleryView(index: 0)
                .environment(viewModel)
                .environment(PresentationState())
                .environment(AppState())
            GalleryView(index: 1)
                .environment(viewModel)
                .environment(PresentationState())
                .environment(AppState())
            GalleryView(index: 2)
                .environment(viewModel)
                .environment(PresentationState())
                .environment(AppState())
        }
    }
#endif
