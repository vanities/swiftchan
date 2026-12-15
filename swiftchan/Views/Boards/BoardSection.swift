//
//  BoardSection.swift
//  swiftchan
//
//  Created on 11/27/21.
//

import SwiftUI
import FourChan

struct BoardSection: View {
    /// How the section's boards are arranged across the width.
    enum Columns: Equatable {
        /// One board to a row.
        case single
        /// Two boards to a row, kept on either side of a bent fold when there is one.
        case pair(FoldLayout.Sides?)
    }

    let headerText: String
    let list: [Board]
    var columns: Columns = .single

    var body: some View {
        return Group {
            Section(header: Text(headerText)
                .font(Font.system(size: 24, weight: .bold, design: .rounded))
                .padding(.leading, 5)
                .padding(.bottom, 5)
            ) {
                switch columns {
                case .single:
                    ForEach(list) { board in
                        link(to: board)
                    }
                case .pair(let fold):
                    ForEach(FoldLayout.pairs(list), id: \.first?.board) { row in
                        HStack(alignment: .top, spacing: fold?.gap ?? 0) {
                            link(to: row[0])
                                .frame(width: fold?.leadingWidth)
                                .frame(maxWidth: fold == nil ? .infinity : nil, maxHeight: .infinity)
                            Group {
                                if row.count > 1 {
                                    link(to: row[1])
                                } else {
                                    Color.clear
                                }
                            }
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                        }
                        // Both boards take the height of the taller one, so their borders line up.
                        .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }

    private func link(to board: Board) -> some View {
        NavigationLink(value: board.board) {
            BoardView(
                name: board.board,
                nsfw: board.isNSFW,
                title: board.title,
                description: board.meta_description.clean
            )
            .padding(.horizontal, 5)
            .id("\(headerText)-\(board.board)")
            .accessibilityIdentifier(AccessibilityIdentifiers.boardButton(board.board))
        }
    }
}

#Preview {
    BoardSection(headerText: "b", list: [])
}
