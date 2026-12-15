// SPDX-License-Identifier: MIT

import ChessCore
import ChessUI
import SwiftUI

/// Only the app knows about its asset catalog. Keep ChessUI's preset list intact.
enum DemoPieceSet: Hashable {
    case builtIn(ChessPieceSet)
    case prism
    case customKnights

    static let customSets: [Self] = [.prism, .customKnights]
    static let gameChoices = ChessPieceSet.availableSets.map(Self.builtIn) + customSets
    static let studyChoices: [Self] = [.builtIn(.sashiteMerida), .builtIn(.classicStaunton)] + customSets

    var displayName: String {
        switch self {
        case .builtIn(let preset): preset.displayName
        case .prism: "Prism (Custom)"
        case .customKnights: "Custom Knights Only"
        }
    }

    /// The preset supplies every piece for which the image lookup returns nil.
    var preset: ChessPieceSet {
        switch self {
        case .builtIn(let set): set
        case .prism, .customKnights: .sashiteMerida
        }
    }

    var defaultScale: CGFloat {
        switch self {
        case .builtIn(let set): set.renderingScale
        case .prism: 0.80
        case .customKnights: 0.82
        }
    }

    func artwork(renderingScale: CGFloat? = nil) -> ChessPieceArtwork? {
        if case .builtIn = self { return nil }
        return ChessPieceArtwork(renderingScale: renderingScale ?? defaultScale) { piece in
            if self == .customKnights && piece.kind != .knight { return nil }
            return Self.prismImage(for: piece)
        }
    }

    // Typed asset references catch an omitted or renamed image at build time.
    private static func prismImage(for piece: Piece) -> Image {
        let white = piece.color == .white
        switch piece.kind {
        case .pawn:   return Image(white ? .prismWhitePawn : .prismBlackPawn)
        case .knight: return Image(white ? .prismWhiteKnight : .prismBlackKnight)
        case .bishop: return Image(white ? .prismWhiteBishop : .prismBlackBishop)
        case .rook:   return Image(white ? .prismWhiteRook : .prismBlackRook)
        case .queen:  return Image(white ? .prismWhiteQueen : .prismBlackQueen)
        case .king:   return Image(white ? .prismWhiteKing : .prismBlackKing)
        }
    }
}
