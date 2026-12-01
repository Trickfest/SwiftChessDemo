//
// SwiftChessDemo provides an iOS SwiftUI chess demo built with SwiftChessTools and embedded engines.
//
// See THIRD_PARTY.md for dependency attribution and license details.
//
// Licensed under the MIT License.
// You may obtain a copy of the License in the LICENSE file
// See the LICENSE file for more information.
//

import ChessCore
import Foundation
import MaiaEmbedded

/// The selected timeline position, captured when the comparison opens.
struct MaiaComparisonPosition {
    let fen: String
    let initialFEN: String
    let moves: [String]
    let ply: Int
    let isBrowsingHistory: Bool
    let sideToMove: PieceColor
    let lastMoveSAN: String?
    let playedMoveUCI: String?

    func compare(
        using provider: MaiaMoveProvider, ratings: [Int], opponentRating: Int
    ) async throws -> MaiaComparisonResult {
        let request = MaiaRequest(initialFEN: initialFEN, moves: moves, useHistory: true)
        let pairs = ratings.map { MaiaRatingPair(selfRating: $0, opponentRating: opponentRating) }
        let predictions = try await provider.compare(request, ratings: pairs)
        try Task.checkCancellation()

        guard let first = predictions.first else { throw MaiaComparisonError.unavailable }
        if first.terminal {
            return MaiaComparisonResult(rows: [], isTerminal: true, otherMoveProbabilities: nil)
        }

        // Take the leading candidates from every rating so a move that is common
        // at only one level still earns a row. Keep the recorded move visible.
        var featured = Set(predictions.flatMap { $0.rankedMoves.prefix(3) })
        if let playedMoveUCI, first.probabilities[playedMoveUCI] != nil {
            featured.insert(playedMoveUCI)
        }
        let game = Game(position: try FENSerializer().validatedPosition(from: fen))
        let serializer = SANSerializer()
        let rows = try featured.map { coordinate in
            let move = try Move(string: coordinate)
            return MaiaComparisonResult.Row(
                id: coordinate,
                san: serializer.san(for: move, in: game),
                probabilities: predictions.map { $0.probabilities[coordinate, default: 0] },
                wasPlayed: coordinate == playedMoveUCI
            )
        }.sorted { lhs, rhs in
            if lhs.wasPlayed != rhs.wasPlayed { return lhs.wasPlayed }
            let lhsPeak = lhs.probabilities.max() ?? 0
            let rhsPeak = rhs.probabilities.max() ?? 0
            return lhsPeak == rhsPeak ? lhs.id < rhs.id : lhsPeak > rhsPeak
        }
        let otherMoves = first.rankedMoves.filter { !featured.contains($0) }
        let otherProbabilities = otherMoves.isEmpty ? nil : predictions.map { prediction in
            otherMoves.reduce(0) { $0 + prediction.probabilities[$1, default: 0] }
        }
        return MaiaComparisonResult(rows: rows, isTerminal: false, otherMoveProbabilities: otherProbabilities)
    }
}

struct MaiaComparisonResult {
    struct Row: Identifiable {
        let id: String
        let san: String
        let probabilities: [Double]
        let wasPlayed: Bool
    }

    let rows: [Row]
    let isTerminal: Bool
    let otherMoveProbabilities: [Double]?
}

enum MaiaComparisonError: LocalizedError {
    case unavailable

    var errorDescription: String? { "Maia comparison is unavailable for this game." }
}
