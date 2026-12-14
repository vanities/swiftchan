//
//  GalleryViewModel.swift
//  swiftchan
//
//  Created on 11/4/21.
//

import SwiftUI

struct Media {
    let index: Int
    let id: URL

    enum Format {
        case image, gif, webm, mp4, none
    }

    let format: Format
    var url: URL
    let thumbnailUrl: URL
    /// Width over height, when the post reports the media's size.
    let aspectRatio: CGFloat?
    var isSelected: Bool = false

    init(index: Int, url: URL, thumbnailUrl: URL, aspectRatio: CGFloat? = nil) {
        self.index = index
        self.id = url
        self.url = url
        self.thumbnailUrl = thumbnailUrl
        self.aspectRatio = aspectRatio
        self.format = Media.detect(url: url)
    }

    static func detect(url: URL) -> Format {
        if url.absoluteString.hasSuffix("jpg") ||
            url.absoluteString.hasSuffix("jpeg") ||
            url.absoluteString.hasSuffix("png") {
            return .image
        } else if url.absoluteString.hasSuffix("gif") {
            return .gif
        } else if url.absoluteString.hasSuffix("webm") {
            return .webm
        } else if url.absoluteString.hasSuffix("mp4") {
            return .mp4
        } else {
            debugPrint("Error! cannot detect media extension", url)
            return .none
        }
    }
}

extension Media: Equatable {
    static func == (lhs: Media, rhs: Media) -> Bool {
        lhs.id == rhs.id &&
        lhs.url == rhs.url &&
        lhs.thumbnailUrl == rhs.thumbnailUrl &&
        lhs.aspectRatio == rhs.aspectRatio &&
        lhs.isSelected == rhs.isSelected
    }
}

extension Media: Identifiable, Hashable { }
