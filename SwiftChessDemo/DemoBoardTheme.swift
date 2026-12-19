// SPDX-License-Identifier: MIT

import ChessUI
import SwiftUI

/// Keep app-defined palettes alongside ChessUI's themes in the Demo's picker.
enum DemoBoardTheme: Hashable {
    case builtIn(ChessBoardTheme)
    case mint

    static let gameChoices = ChessBoardTheme.availableThemes.map(Self.builtIn) + [.mint]

    var displayName: String {
        switch self {
        case .builtIn(let theme): theme.displayName
        case .mint: "Mint (Custom)"
        }
    }

    func apply(to board: ChessBoardModel) {
        switch self {
        case .builtIn(let theme):
            board.customBoardColors = nil
            board.boardTheme = theme
        case .mint:
            // Leave the underlying theme and its last-move highlight in place.
            board.customBoardColors = ChessBoardColors(
                lightSquare: Color(red: 0.85, green: 0.99, blue: 0.97),
                darkSquare: Color(red: 0.15, green: 0.48, blue: 0.45),
                coordinateLabel: Color(red: 0.06, green: 0.22, blue: 0.20),
                coordinateLabelOnDarkSquare: .white,
                selected: Color(red: 0.16, green: 0.07, blue: 0.40),
                hinted: Color(red: 0.42, green: 0.03, blue: 0.08),
                legalMove: Color(red: 0.02, green: 0.11, blue: 0.14).opacity(0.55)
            )
        }
    }
}
