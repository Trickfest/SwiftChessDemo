// SPDX-License-Identifier: MIT

import ChessCore

/// Material belongs to the displayed position, independently of engine scores.
struct GameMaterial: Equatable {
    struct Capture: Identifiable, Equatable {
        let piece: Piece
        let count: Int
        var id: Piece { piece }
    }

    let whiteAdvantage: Int
    private let captured: [Piece: Int]

    init(timeline: GameTimeline, displayedGame: Game) {
        // Start at the actual root, including games that start from a FEN.
        // A promotion exchanges a pawn for a new piece without losing either
        // to the opponent. Only promotions through the displayed ply count.
        var inventory: [Piece: Int] = [:]
        for (_, piece) in timeline.initialPosition.board.enumeratedPieces() {
            inventory[piece, default: 0] += 1
        }
        for record in timeline.moveRecords.prefix(displayedGame.moveHistory.count) {
            guard let promotion = record.move.promotion else { continue }
            inventory[Piece(kind: .pawn, color: record.side), default: 0] -= 1
            inventory[Piece(kind: promotion, color: record.side), default: 0] += 1
        }

        // What remains after subtracting the board was captured, including
        // en passant pawns and promoted pieces that were later taken.
        var balance = 0
        for (_, piece) in displayedGame.position.board.enumeratedPieces() {
            inventory[piece, default: 0] -= 1
            balance += piece.color == .white ? piece.kind.materialValue : -piece.kind.materialValue
        }
        whiteAdvantage = balance
        captured = inventory.filter { $0.value > 0 }
    }

    func captures(by side: PieceColor) -> [Capture] {
        [PieceKind.pawn, .knight, .bishop, .rook, .queen].compactMap { kind in
            let piece = Piece(kind: kind, color: side.opposite)
            guard let count = captured[piece] else { return nil }
            return Capture(piece: piece, count: count)
        }
    }

    /// Without a human player, name the side ahead instead of assuming White.
    func score(for human: PieceColor?) -> String {
        guard whiteAdvantage != 0 else { return "Even" }
        let leader: PieceColor = whiteAdvantage > 0 ? .white : .black
        let points = abs(whiteAdvantage)
        guard let human else { return "\(leader.displayName) +\(points)" }
        return human == leader ? "+\(points)" : "−\(points)"
    }

    func spokenScore(for human: PieceColor?) -> String {
        guard whiteAdvantage != 0 else { return "Even" }
        let leader: PieceColor = whiteAdvantage > 0 ? .white : .black
        let points = abs(whiteAdvantage)
        let amount = "\(points) \(points == 1 ? "point" : "points")"
        guard let human else { return "\(leader.displayName) leads by \(amount)" }
        return human == leader ? "You are ahead by \(amount)" : "You are behind by \(amount)"
    }
}

private extension PieceKind {
    var materialValue: Int {
        switch self {
        case .pawn: 1
        case .knight, .bishop: 3
        case .rook: 5
        case .queen: 9
        case .king: 0
        }
    }
}
